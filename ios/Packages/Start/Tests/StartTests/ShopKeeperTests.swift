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
  }
  let state = Mutex(State())
  func prices() async -> [String: String] {
    Dictionary(uniqueKeysWithValues: ShopRules.Product.all.map { ($0.key, "$1.99") })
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
  func says() async -> AppleSays { state.withLock { $0.says } }
  func restore() async -> Bool { state.withLock { $0.reachable } }
  func finish(receipt: Data) async {
    state.withLock {
      $0.finished.append(receipt)
      $0.says.unsent.removeAll { $0.receipt == receipt }
    }
  }
  func gift(in receipt: Data) async -> ShopRules.Product? {
    receipt == Data([9]) ? .gift(lake) : nil
  }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

private final class FakeCloud: Travelling, Sendable {
  let held = Mutex([String: Data]())
  func items(_ prefix: String) throws -> [String: Data] {
    held.withLock { $0.filter { $0.key.hasPrefix(prefix) } }
  }
  func write(_ data: Data, to name: String) throws { held.withLock { $0[name] = data } }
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
    var takes = false
    var sent: [AppCommand] = []
    await keeper.give { command in
      sent.append(command)
      return takes
    }
    await phone.send(.buy(.giftWindow(lake, to: friend)), keeper)
    #expect(phone.store.state.withLock { $0.finished.isEmpty })
    takes = true
    await phone.keeper().give { command in
      sent.append(command)
      return takes
    }
    #expect(sent.last == .friends(.give(lake, receipt: Data([1]), to: friend)))
    #expect(phone.store.state.withLock { $0.finished } == [Data([1])])
  }

  @Test func aGiftReceivedIsTheirsOnANewIPhoneAndKeepsNothingAboutWhoGaveIt() async throws {
    let phone = try ShopPhone()
    let keeper = phone.keeper()
    let gift = FriendsNow.Present(
      id: "gift", friend: UUID(), window: lake, receipt: Data([9]))
    _ = phone.shown(keeper) { $0.friendsNow.allGifts = [gift] }
    for _ in 0..<100 where phone.cloud.held.withLock({ $0.isEmpty }) { await Task.yield() }
    let kept = phone.cloud.held.withLock { $0 }
    #expect(kept == ["window-gift.lake": Data(#"{"from":"gift"}"#.utf8)])
    keeper.forget()
    let new = try ShopPhone()
    new.cloud.held.withLock { $0 = kept }
    #expect(new.shelf(new.keeper()).has(lake))
  }
}
