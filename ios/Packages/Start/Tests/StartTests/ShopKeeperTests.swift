import Foundation
import FriendsPages
import Promises
import SavedFiles
import ShopRules
import StandIns
import StartKeepers
import Synchronization
import Testing

private let lake = WindowID(rawValue: "lake")

private final class FakeStore: Store, Sendable {
  struct State {
    var next = Bought.done(receipt: Data([1]))
    var says = AppleSays()
    var reachable = true
    var finished: [Data] = []
    var bought: [ShopRules.Product] = []
    var offline = false
    /// Apple has been asked and hasn't answered yet.
    var isSlow = false
    var asked = 0
  }
  let state = Mutex(State())
  func prices() async -> [String: String] {
    let offline = state.withLock {
      $0.asked += 1
      return $0.offline
    }
    while state.withLock({ $0.isSlow }) { try? await Task.sleep(for: .milliseconds(2)) }
    if offline { return [:] }
    return Dictionary(uniqueKeysWithValues: ShopRules.Product.all.map { ($0.key, "$1.99") })
  }
  func buy(_ product: ShopRules.Product) async -> Bought {
    state.withLock {
      $0.bought.append(product)
      if case .done(let receipt) = $0.next {
        if product.isGift {
          $0.says.unsent.append(Unsent(product, receipt: receipt))
        } else {
          $0.says.owned.append(product)
        }
      }
      return $0.next
    }
  }
  func says() async -> AppleSays {
    state.withLock {
      $0.asked += 1
      return $0.says
    }
  }
  func restore() async -> Bool { state.withLock { $0.reachable } }
  func finish(receipt: Data) async {
    state.withLock {
      $0.finished.append(receipt)
      $0.says.unsent.removeAll { $0.receipt == receipt }
    }
  }
  func gift(in receipt: Data) async -> ShopRules.Product? {
    receipt == Data("Apple 1830000000".utf8) ? .gift(lake) : nil
  }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

private final class FakeCloud: Travelling, Sendable {
  let held = Mutex([String: Data]())
  let isShut = Mutex(false)
  let opened = Mutex(0)
  struct Shut: Error {}
  func items(_ prefix: String) throws -> [String: Data] {
    opened.withLock { $0 += 1 }
    return held.withLock { $0.filter { $0.key.hasPrefix(prefix) } }
  }
  func remove(_ name: String) throws {}
  func write(_ data: Data, to name: String) throws {
    if isShut.withLock({ $0 }) { throw Shut() }
    held.withLock { $0[name] = data }
  }
}

@MainActor private struct ShopPhone {
  let store = FakeStore()
  let cloud = FakeCloud()
  let folder = FileManager.default.temporaryDirectory
    .appendingPathComponent("shop-\(UUID().uuidString)")

  init() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  func keeper() -> ShopKeeper {
    ShopKeeper(PartContext(kept: folder), store: store, cloud: cloud)
  }

  /// Noon, long before anything locks.
  func shown(_ keeper: ShopKeeper, _ change: (inout Snapshot) -> Void = { _ in }) -> Snapshot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let noon = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 12))
    var now = Snapshot(
      now: noon ?? .distantPast, calendar: calendar,
      lock: LockStatus(.open, span: nil, apps: 6, unlocksLeft: nil, version: 1), sky: .toronto)
    change(&now)
    keeper.fill(&now)
    return now
  }

  /// Does something, then waits until Apple's answer to it has been taken in, however busy the
  /// machine is. The keeper says so with `changed`.
  func answered(_ keeper: ShopKeeper, after act: () async throws -> Void) async throws {
    var isAnswered = false
    keeper.changed = { isAnswered = true }
    try await act()
    while !isAnswered { try await Task.sleep(for: .milliseconds(2)) }
  }

  func shelf(_ keeper: ShopKeeper) -> Shelf { shown(keeper).own[.shop] ?? Shelf() }

  func send(_ command: WindowCommand, _ keeper: ShopKeeper) async {
    _ = await keeper.carryOut(.window(command), at: shown(keeper).now)
  }
}

@MainActor @Suite struct ShopKeeperTests {
  @Test func boughtIsStillThereAtTheNextStart() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    await phone.send(.buy(.window(lake)), keeper)
    #expect(phone.shelf(keeper).outcome == Outcome(.window(lake), .bought))
    #expect(phone.shelf(phone.keeper()).has(lake))
  }

  @Test func cancelledSaysNothingAndFailedAndWaitingDo() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    phone.store.state.withLock { $0.next = .cancelled }
    await phone.send(.buy(.window(lake)), keeper)
    #expect(phone.shelf(keeper).outcome == nil)
    phone.store.state.withLock { $0.next = .failed }
    await phone.send(.buy(.window(lake)), keeper)
    #expect(phone.shelf(keeper).outcome?.kind == .failed)
    phone.store.state.withLock { $0.next = .waiting }
    await phone.send(.buy(.window(lake)), keeper)
    let shelf = phone.shelf(keeper)
    #expect(shelf.outcome?.kind == .waiting && shelf.waiting == ["window.lake"])
  }

  @Test func restoreSaysWhatItFound() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    await phone.send(.restore, keeper)
    #expect(phone.shelf(keeper).restored == .nothing)
    phone.store.state.withLock { $0.says.owned = [.window(lake)] }
    await phone.send(.restore, keeper)
    #expect(phone.shelf(keeper).restored == .found)
    phone.store.state.withLock { $0.reachable = false }
    await phone.send(.restore, keeper)
    #expect(phone.shelf(keeper).restored == .unreachable)
  }

  @Test func aRefundIsHeardFromApple() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    await phone.send(.buy(.window(lake)), keeper)
    await phone.send(.use(lake), keeper)
    phone.store.state.withLock {
      $0.says = AppleSays(refunded: [.window(lake)])
    }
    await phone.send(.restore, keeper)
    #expect(phone.shelf(keeper).refund?.window == lake)
    #expect(phone.shown(keeper).window == lake)
  }

  @Test func noGiftIsSoldUntilSomethingCanCarryIt() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    let friend = UUID()
    await phone.send(.buy(.giftWindow(lake, to: friend)), keeper)
    #expect(phone.store.state.withLock { $0.bought.isEmpty })
    #expect(phone.shown(keeper).facts[FactKey<[WindowPrice]>.giftPrices] == nil)
  }

  @Test func aGiftIsFinishedOnlyOnceTheFriendsPartHasIt() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    let friend = UUID()
    await keeper.give { _ in false }
    await phone.send(.buy(.giftWindow(lake, to: friend)), keeper)
    #expect(phone.store.state.withLock { $0.finished.isEmpty })
    // The next start, when the friends' part can take it.
    var sent: [AppCommand] = []
    await phone.keeper().give { command in
      sent.append(command)
      return true
    }
    #expect(sent == [.friends(.give(lake, receipt: Data([1]), to: friend))])
    #expect(phone.store.state.withLock { $0.finished } == [Data([1])])
  }

  @Test func aGiftReceivedIsTheirsOnANewIPhoneAndKeepsNothingOfTheReceipt() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    let receipt = Data("Apple 1830000000".utf8)
    let gift = FriendsNow.Present(id: "gift", friend: UUID(), window: lake, receipt: receipt)
    var sent: [AppCommand] = []
    await keeper.give { command in
      sent.append(command)
      return true
    }
    _ = phone.shown(keeper) { $0.friendsNow.allGifts = [gift] }
    for _ in 0..<1000 where sent.isEmpty { await Task.yield() }
    // The window was theirs before the receipt could be dropped.
    #expect(sent == [.friends(.checkedGift("gift", isReal: true))])
    #expect(phone.shelf(keeper).has(lake))
    let kept = phone.cloud.held.withLock { $0 }
    #expect(kept == ["window-gift.lake": Data(#"{"from":"gift"}"#.utf8)])
    let files = try FileManager.default.contentsOfDirectory(
      at: phone.folder, includingPropertiesForKeys: nil)
    for file in files {
      let text = String(decoding: try Data(contentsOf: file), as: UTF8.self)
      for part in ["1830000000", receipt.base64EncodedString()] {
        #expect(!text.contains(part), "\(file.lastPathComponent)")
      }
    }
    keeper.forget()
    let new = try ShopPhone()
    new.cloud.held.withLock { $0 = kept }
    #expect(new.shelf(new.keeper()).has(lake))
  }

  @Test func aForgedGiftHangsNothing() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    var sent: [AppCommand] = []
    await keeper.give { command in
      sent.append(command)
      return true
    }
    let gift = FriendsNow.Present(id: "no", friend: UUID(), window: lake, receipt: Data([9]))
    _ = phone.shown(keeper) { $0.friendsNow.allGifts = [gift] }
    for _ in 0..<1000 where sent.isEmpty { await Task.yield() }
    #expect(sent == [.friends(.checkedGift("no", isReal: false))])
    #expect(phone.cloud.held.withLock { $0.isEmpty })
    #expect(!phone.shelf(keeper).has(lake))
  }

  @Test func aReceiptWaitsUntilTheFriendsPartCanBeToldToForgetIt() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    let gift = FriendsNow.Present(
      id: "gift", friend: UUID(), window: lake, receipt: Data("Apple 1830000000".utf8))
    _ = phone.shown(keeper) { $0.friendsNow.allGifts = [gift] }
    for _ in 0..<100 { await Task.yield() }
    var sent: [AppCommand] = []
    await keeper.give { command in
      sent.append(command)
      return true
    }
    for _ in 0..<1000 where sent.isEmpty { await Task.yield() }
    #expect(sent == [.friends(.checkedGift("gift", isReal: true))])
  }

  @Test func aPaymentNobodyIsWrittenDownForIsTheirBuyersToPlace() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    let friend = UUID()
    phone.store.state.withLock {
      $0.says.unsent = [Unsent(.gift(lake), receipt: Data([5]), token: UUID(), transaction: "7")]
    }
    var sent: [AppCommand] = []
    await keeper.give { command in
      sent.append(command)
      return true
    }
    let home = phone.shown(keeper)
    #expect(phone.shelf(keeper).stranded == lake)
    #expect(home.facts.value(.homeQuestion, at: home.now)?.opens == .giftUnsent)
    #expect(sent.isEmpty)
    _ = await keeper.carryOut(
      .own(try OwnCommand("shop", ShopAsk.giveGift(to: friend))), at: home.now)
    #expect(sent == [.friends(.give(lake, receipt: Data([5]), to: friend))])
    #expect(phone.shelf(keeper).stranded == nil)
    #expect(phone.store.state.withLock { $0.finished } == [Data([5])])
  }

  @Test func aPaymentNobodyIsWrittenDownForCanBeKept() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    phone.store.state.withLock {
      $0.says.unsent = [Unsent(.gift(lake), receipt: Data([5]), token: UUID(), transaction: "7")]
    }
    await keeper.give { _ in true }
    let now = phone.shown(keeper).now
    _ = await keeper.carryOut(.own(try OwnCommand("shop", ShopAsk.keepGift)), at: now)
    #expect(phone.shelf(keeper).has(lake))
    #expect(phone.store.state.withLock { $0.finished } == [Data([5])])
  }

  @Test func anApprovalThatComesAfterARestartStillFindsItsFriend() async throws {
    let phone = try ShopPhone()
    let (keeper, friend, token) = (phone.keeper(), UUID(), UUID())
    let first = ShopKeeper(
      PartContext(kept: phone.folder), store: phone.store, cloud: phone.cloud,
      newToken: { token })
    await first.give { _ in true }
    phone.store.state.withLock { $0.next = .waiting }
    await phone.send(.buy(.giftWindow(lake, to: friend)), first)
    phone.store.state.withLock {
      $0.says.unsent = [Unsent(.gift(lake), receipt: Data([6]), token: token, transaction: "8")]
    }
    var sent: [AppCommand] = []
    await keeper.give { command in
      sent.append(command)
      return true
    }
    #expect(sent == [.friends(.give(lake, receipt: Data([6]), to: friend))])
  }

  @Test func aPaidGiftThatCannotBeKeptIsNeverSaidToBeUncharged() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    phone.store.state.withLock {
      $0.says.unsent = [Unsent(.gift(lake), receipt: Data([5]), token: UUID(), transaction: "7")]
    }
    phone.cloud.isShut.withLock { $0 = true }
    await keeper.give { _ in true }
    let now = phone.shown(keeper).now
    _ = await keeper.carryOut(.own(try OwnCommand("shop", ShopAsk.keepGift)), at: now)
    let shelf = phone.shelf(keeper)
    #expect(shelf.stranded == lake && shelf.isStrandedUnsaved)
    #expect(phone.store.state.withLock { $0.finished.isEmpty })
  }

  /// A page is filled on every tap, so that must cost nothing but what's in memory.
  @Test(.timeLimit(.minutes(1)))
  func lookingAgainOpensNoKeychainAndAsksNoStore() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    let day = Night(year: 2027, month: 1, day: 3)
    let night = PastNight(
      day, NightRecord(night: day, planned: nil, start: .onTime, end: .onTime, version: 1))
    try await phone.answered(keeper) { _ = phone.shown(keeper) { $0.past = [night] } }
    let opened = phone.cloud.opened.withLock { $0 }
    // The prices and what's theirs, once each.
    #expect(phone.store.state.withLock { $0.asked } == 2)
    for _ in 0..<20 { _ = phone.shown(keeper) { $0.past = [night] } }
    // Time for anything a look set going. A busy machine can only make this see less.
    try await Task.sleep(for: .milliseconds(100))
    #expect(phone.cloud.opened.withLock { $0 } == opened)
    #expect(phone.store.state.withLock { $0.asked } == 2)
  }

  @Test(.timeLimit(.minutes(1)))
  func withNoNetworkAtTheStartThePricesAreAskedForAgain() async throws {
    let phone = try ShopPhone()
    phone.store.state.withLock { $0.offline = true }
    let keeper = phone.keeper()
    try await phone.answered(keeper) { _ = phone.shelf(keeper) }
    #expect(phone.shelf(keeper).prices.isEmpty)
    phone.store.state.withLock { $0.offline = false }
    let ask = try OwnCommand("shop", ShopAsk.prices)
    try await phone.answered(keeper) {
      _ = await keeper.carryOut(.own(ask), at: phone.shown(keeper).now)
    }
    #expect(!phone.shelf(keeper).prices.isEmpty)
  }

  /// Someone tapping through windows while Apple is slow asks it nothing more.
  @Test(.timeLimit(.minutes(1)))
  func appleIsNotAskedAgainWhileItsAnswerIsOnItsWay() async throws {
    let phone = try ShopPhone()
    phone.store.state.withLock { $0.isSlow = true }
    let keeper = phone.keeper()
    let ask = try OwnCommand("shop", ShopAsk.prices)
    try await phone.answered(keeper) {
      let now = phone.shown(keeper).now
      while phone.store.state.withLock({ $0.asked }) == 0 {
        try await Task.sleep(for: .milliseconds(2))
      }
      for _ in 0..<5 { _ = await keeper.carryOut(.own(ask), at: now) }
      try await Task.sleep(for: .milliseconds(50))
      phone.store.state.withLock { $0.isSlow = false }
    }
    #expect(phone.store.state.withLock { $0.asked } == 2)
  }

  /// The app was closed before it could write anything down, or someone else said yes a day later.
  @Test(.timeLimit(.minutes(1)))
  func whatApplePaidForIsTheirsAtTheNextStart() async throws {
    let phone = try ShopPhone()
    phone.store.state.withLock { $0.says.owned = [.window(lake)] }
    let keeper = phone.keeper()
    try await phone.answered(keeper) { _ = phone.shelf(keeper) }
    #expect(phone.shelf(keeper).has(lake))
  }

  /// A clock set months ahead brings no nights with it: only a night the lock wrote down counts.
  @Test func aClockSetForwardEarnsNothing() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    _ = phone.shown(keeper)
    let later = phone.shown(keeper) { $0.past = [] }
    #expect((later.own[.shop] ?? Shelf()).freeToChoose == 0)
    #expect(phone.cloud.held.withLock { $0.isEmpty })
  }
}
