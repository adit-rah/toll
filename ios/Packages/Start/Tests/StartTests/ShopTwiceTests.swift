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
private let rain = WindowID(rawValue: "rain")

private final class SlowTill: Store, Sendable {
  struct State {
    var bought: [ShopRules.Product] = []
    var isPaying = true
  }
  let state = Mutex(State())
  func prices() async -> [String: String] { [:] }
  func buy(_ product: ShopRules.Product) async -> Bought {
    state.withLock { $0.bought.append(product) }
    while state.withLock({ $0.isPaying }) { try? await Task.sleep(for: .milliseconds(2)) }
    return .done(receipt: Data([1]))
  }
  func says() async -> AppleSays { AppleSays() }
  func restore() async -> Bool { true }
  func finish(receipt: Data) async {}
  func gift(in receipt: Data) async -> ShopRules.Product? { nil }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

private final class SharedKeychain: Travelling, Sendable {
  let held = Mutex([String: Data]())
  func items(_ prefix: String) throws -> [String: Data] {
    held.withLock { $0.filter { $0.key.hasPrefix(prefix) } }
  }
  func remove(_ name: String) throws {}
  func write(_ data: Data, to name: String) throws { held.withLock { $0[name] = data } }
  var given: Int { held.withLock { $0.keys.count { $0.hasPrefix(TravelNames.given) } } }
}

@MainActor private func phone(_ cloud: SharedKeychain, _ store: SlowTill) throws -> ShopKeeper {
  let folder = FileManager.default.temporaryDirectory
    .appendingPathComponent("shop-\(UUID().uuidString)")
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  return ShopKeeper(PartContext(kept: folder), store: store, cloud: cloud)
}

/// Noon, long before anything locks.
@MainActor private func shown(_ keeper: ShopKeeper, owed: Bool = false) -> Snapshot {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  let noon = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 12))
  var now = Snapshot(
    now: noon ?? .distantPast, calendar: calendar,
    lock: LockStatus(.open, span: nil, apps: 6, unlocksLeft: nil, version: 1), sky: .toronto)
  now.friendsNow.mayChooseWindow = owed
  keeper.fill(&now)
  return now
}

@MainActor private func send(
  _ command: WindowCommand, _ keeper: ShopKeeper, owed: Bool = false
) async {
  _ = await keeper.carryOut(.window(command), at: shown(keeper, owed: owed).now)
}

@MainActor @Suite struct ShopTwiceTests {
  @Test func thirtyNightsAreOneFreeWindowOnTwoIPhones() async throws {
    let cloud = SharedKeychain()
    #expect(cloud.keep(NightCount(count: 30)))
    let store = SlowTill()
    let first = try phone(cloud, store)
    let second = try phone(cloud, store)
    _ = shown(first)
    _ = shown(second)
    await send(.choseFree(lake), first)
    await send(.choseFree(rain), second)
    #expect(cloud.given == 1)
  }

  @Test func aFirstFriendBringsOneWindowEvenAfterEverythingIsDeleted() async throws {
    let cloud = SharedKeychain()
    let store = SlowTill()
    await send(.choseFree(lake), try phone(cloud, store), owed: true)
    #expect(cloud.given == 1)
    // A new start has no friends' file, so the next friend looks like the first.
    let again = try phone(cloud, store)
    #expect(!shown(again, owed: true).friendsNow.mayChooseWindow)
    await send(.choseFree(rain), again, owed: true)
    #expect(cloud.given == 1)
  }

  @Test func twoTapsOnBuyAskForMoneyOnce() async throws {
    let store = SlowTill()
    let keeper = try phone(SharedKeychain(), store)
    let now = shown(keeper).now
    let taps = (0..<2).map { _ in
      Task { _ = await keeper.carryOut(.window(.buy(.window(lake))), at: now) }
    }
    try await Task.sleep(for: .milliseconds(100))
    store.state.withLock { $0.isPaying = false }
    for tap in taps { await tap.value }
    #expect(store.state.withLock { $0.bought.count } == 1)
  }
}
