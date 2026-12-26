import Foundation
import Promises
import SavedFiles
import ShopRules
import Start
import StandIns
import StartKeepers
import Synchronization
import Testing

private let lake = WindowID(rawValue: "lake")
private let rain = WindowID(rawValue: "rain")
private let gift = ShopItem.giftWindow

private final class TillStore: Store, Sendable {
  struct State {
    var next: Bought?
    var says = AppleSays()
    var charged = 0
    var sold = 0
  }
  let state = Mutex(State())
  func prices() async -> [String: String] {
    Dictionary(uniqueKeysWithValues: ShopRules.Product.all.map { ($0.key, "$1.99") })
  }
  func buy(_ product: ShopRules.Product) async -> Bought {
    state.withLock {
      $0.sold += 1
      let result = $0.next ?? .done(receipt: Data([UInt8($0.sold)]))
      if case .done(let receipt) = result {
        $0.charged += 1
        if product.isGift {
          $0.says.unsent.append(Unsent(product, receipt: receipt))
        } else {
          $0.says.owned.append(product)
        }
      }
      return result
    }
  }
  func says() async -> AppleSays { state.withLock { $0.says } }
  func restore() async -> Bool { true }
  func finish(receipt: Data) async {
    state.withLock { $0.says.unsent.removeAll { $0.receipt == receipt } }
  }
  func gift(in receipt: Data) async -> ShopRules.Product? { .gift(lake) }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

private final class Keychain: Travelling, Sendable {
  struct State {
    var items: [String: Data] = [:]
    var isShut = false
  }
  let state = Mutex(State())
  struct Shut: Error {}
  func items(_ prefix: String) throws -> [String: Data] {
    state.withLock { $0.items.filter { $0.key.hasPrefix(prefix) } }
  }
  func write(_ data: Data, to name: String) throws {
    try state.withLock {
      if $0.isShut { throw Shut() }
      $0.items[name] = data
    }
  }
}

private struct FullDisk: Disk {
  let real = PhoneDisk()
  func look(at url: URL) -> OnDisk { real.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    throw CocoaError(.fileWriteOutOfSpace)
  }
  func move(_ url: URL, over other: URL) throws { try real.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { throw CocoaError(.fileWriteOutOfSpace) }
  func changed(_ url: URL) -> Date? { real.changed(url) }
  func remove(_ url: URL) throws { try real.remove(url) }
  func names(in folder: URL) -> [String]? { real.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws { try real.make(folder: folder) }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { real.hold(url, body) }
}

@MainActor private struct Till {
  let store = TillStore()
  let cloud = Keychain()
  let folder = FileManager.default.temporaryDirectory
    .appendingPathComponent("till-\(UUID().uuidString)")

  init() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  func keeper(disk: any Disk = PhoneDisk()) -> ShopKeeper {
    ShopKeeper(PartContext(kept: folder, disk: disk), store: store, cloud: cloud)
  }

  var noon: Date { at(hour: 12) }

  func at(hour: Int) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let parts = DateComponents(year: 2027, month: 1, day: 4, hour: hour, minute: 30)
    return calendar.date(from: parts) ?? .distantPast
  }

  @discardableResult
  func shown(_ keeper: ShopKeeper, _ change: (inout Snapshot) -> Void = { _ in }) -> Snapshot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    var now = Snapshot(
      now: noon, calendar: calendar,
      lock: LockStatus(.open, span: nil, apps: 6, unlocksLeft: nil, version: 1), sky: .toronto)
    change(&now)
    keeper.fill(&now)
    return now
  }

  func shelf(_ keeper: ShopKeeper) -> Shelf { shown(keeper).own[.shop] ?? Shelf() }

  @discardableResult
  func send(_ command: WindowCommand, _ keeper: ShopKeeper) async -> PartAnswer? {
    await keeper.carryOut(.window(command), at: noon)
  }

  /// Lets the work the keeper starts by itself finish.
  func rest() async {
    for _ in 0..<200 { await Task.yield() }
  }

  func nights(_ count: Int) -> [PastNight] {
    (0..<count).map {
      let night = Night(year: 2027, month: 1, day: 1).adding($0 - 40, in: .current)
      return PastNight(
        night,
        NightRecord(night: night, planned: nil, start: .onTime, end: .onTime, version: 1))
    }
  }
}

@MainActor private final class Carrier {
  var carried: [UUID] = []
  var gone: Set<UUID> = []
  func take(_ command: AppCommand) -> Bool {
    guard case .friends(.give(_, _, let friend)) = command, !gone.contains(friend) else {
      return false
    }
    carried.append(friend)
    return true
  }
}

@MainActor @Suite struct ShopBreakerKeeper {
  @Test func aGiftGoesToTheFriendItWasPaidFor() async throws {
    let till = try Till()
    let keeper = till.keeper()
    let carrier = Carrier()
    await keeper.give { carrier.take($0) }
    till.shown(keeper)
    let (first, second) = (UUID(), UUID())
    till.store.state.withLock { $0.next = .failed }
    await till.send(.buy(gift(lake, first)), keeper)
    till.store.state.withLock { $0.next = nil }
    await till.send(.buy(gift(lake, second)), keeper)
    #expect(carrier.carried == [second])
  }

  @Test func aRemovedFriendsGiftDoesNotHoldBackTheNextOne() async throws {
    let till = try Till()
    let keeper = till.keeper()
    let carrier = Carrier()
    await keeper.give { carrier.take($0) }
    till.shown(keeper)
    let (removed, other) = (UUID(), UUID())
    carrier.gone = [removed]
    await till.send(.buy(gift(lake, removed)), keeper)
    await till.send(.buy(gift(lake, other)), keeper)
    #expect(carrier.carried.contains(other))
  }

  @Test func noMoneyIsTakenForAGiftWhoseFriendCannotBeSaved() async throws {
    let till = try Till()
    let keeper = till.keeper(disk: FullDisk())
    let carrier = Carrier()
    await keeper.give { carrier.take($0) }
    till.shown(keeper)
    carrier.gone = []
    let friend = UUID()
    carrier.gone = [friend]
    await till.send(.buy(gift(lake, friend)), keeper)
    #expect(till.store.state.withLock { $0.charged } == 0)
  }

  @Test func aDamagedFileDoesNotStopEverythingBeingSavedForGood() async throws {
    let till = try Till()
    try Data("not a file".utf8).write(to: till.folder.appendingPathComponent("view.json"))
    let keeper = till.keeper()
    till.shown(keeper)
    await till.send(.buy(.window(lake)), keeper)
    await till.send(.use(lake), keeper)
    #expect(till.shown(keeper).window == lake)
    #expect(till.shown(till.keeper()).window == lake)
  }

  @Test func theFriendsFreeWindowIsNotAnsweredAsChosenWhenItWasNot() async throws {
    let till = try Till()
    let keeper = till.keeper()
    till.cloud.state.withLock { $0.isShut = true }
    till.shown(keeper) { $0.friendsNow.mayChooseWindow = true }
    let answer = await till.send(.choseFree(lake), keeper)
    #expect(!till.shelf(keeper).has(lake))
    // The page sends the friends' part "chosen" right after this, which uses the offer up.
    #expect(answer != .done)
  }

  @Test func aChoiceMadeAfterTheShopClosedIsNotAnsweredAsChosen() async throws {
    let till = try Till()
    let keeper = till.keeper()
    till.shown(keeper) { $0.friendsNow.mayChooseWindow = true }
    // The page was left open into the evening.
    let answer = await keeper.carryOut(.window(.choseFree(lake)), at: till.at(hour: 21))
    #expect(!till.shelf(keeper).has(lake))
    #expect(answer != .done)
  }

  @Test func aGiftTheKeychainRefusedIsSavedAtTheNextChance() async throws {
    let till = try Till()
    let keeper = till.keeper()
    let present = FriendsNow.Present(
      id: "gift", friend: UUID(), window: lake, receipt: Data([9]))
    till.cloud.state.withLock { $0.isShut = true }
    till.shown(keeper) { $0.friendsNow.allGifts = [present] }
    await till.rest()
    till.cloud.state.withLock { $0.isShut = false }
    till.shown(keeper) { $0.friendsNow.allGifts = [present] }
    await till.rest()
    #expect(till.cloud.state.withLock { $0.items["window-gift.lake"] } != nil)
  }

  @Test func theNightCountNeverGoesBackWhenAnotherIPhoneHasCountedMore() async throws {
    let till = try Till()
    let keeper = till.keeper()
    till.shown(keeper) { $0.past = till.nights(1) }
    await till.rest()
    // iCloud Keychain brings what the other iPhone saved: more nights, and one free window used.
    let theirs = NightCount(count: 45, used: 1)
    let data = try JSONEncoder().encode(theirs)
    till.cloud.state.withLock { $0.items["window-nights"] = data }
    till.shown(keeper) { $0.past = till.nights(2) }
    let kept = till.cloud.state.withLock { $0.items["window-nights"] } ?? Data()
    let after = try JSONDecoder().decode(NightCount.self, from: kept)
    #expect(after.count >= 45)
    #expect(after.used == 1)
  }

  @Test func aPurchaseThatArrivedByItselfIsNoLongerSaidToHaveFailed() async throws {
    let till = try Till()
    let keeper = till.keeper()
    till.shown(keeper)
    await till.rest()
    till.store.state.withLock { $0.next = .failed }
    await till.send(.buy(.window(lake)), keeper)
    till.store.state.withLock { $0.says.owned = [.window(lake)] }
    await till.send(.restore, keeper)
    #expect(till.shelf(keeper).has(lake))
    #expect(till.shelf(keeper).outcome?.kind != .failed)
  }
}
