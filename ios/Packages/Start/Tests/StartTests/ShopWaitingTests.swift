import Foundation
import Promises
import SavedFiles
import ShopRules
import StandIns
import StartKeepers
import Synchronization
import Testing

private let lake = WindowID(rawValue: "lake")

private final class Counter: Store, Sendable {
  struct State {
    var next = Bought.waiting
    var says = AppleSays()
    var bought: [ShopRules.Product] = []
    var pricesHang = false
  }
  let state = Mutex(State())
  func prices() async -> [String: String] {
    while state.withLock({ $0.pricesHang }) { try? await Task.sleep(for: .milliseconds(2)) }
    return [:]
  }
  func buy(_ product: ShopRules.Product) async -> Bought {
    state.withLock {
      $0.bought.append(product)
      return $0.next
    }
  }
  func says() async -> AppleSays { state.withLock { $0.says } }
  func restore() async -> Bool { true }
  func finish(receipt: Data) async {}
  func gift(in receipt: Data) async -> ShopRules.Product? { nil }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

private final class Ring: Travelling, Sendable {
  let held = Mutex([String: Data]())
  func items(_ prefix: String) throws -> [String: Data] {
    held.withLock { $0.filter { $0.key.hasPrefix(prefix) } }
  }
  func write(_ data: Data, to name: String) throws { held.withLock { $0[name] = data } }
  func remove(_ name: String) throws { held.withLock { $0[name] = nil } }
  var given: Int { held.withLock { $0.keys.count { $0.hasPrefix(TravelNames.given) } } }
}

@MainActor private struct Counterside {
  let store = Counter()
  let cloud = Ring()
  let keeper: ShopKeeper

  init(nights: NightCount = .init(count: 30), given: Held? = nil) throws {
    let folder = FileManager.default.temporaryDirectory
      .appendingPathComponent("shop-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    #expect(cloud.keep(nights))
    if let given { #expect(cloud.keep(given)) }
    keeper = ShopKeeper(PartContext(kept: folder), store: store, cloud: cloud)
  }

  @discardableResult
  func shown(day: Int = 4, hour: Int = 12) -> Snapshot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let date = calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour))
    var now = Snapshot(
      now: date ?? .distantPast, calendar: calendar,
      lock: LockStatus(.open, span: nil, apps: 6, unlocksLeft: nil, version: 1), sky: .toronto)
    keeper.fill(&now)
    return now
  }

  var shelf: Shelf { shown().own[.shop] ?? Shelf() }

  func send(_ command: WindowCommand) async {
    _ = await keeper.carryOut(.window(command), at: shown().now)
  }

  /// Until Apple's first answer is in.
  func heard(_ done: () -> Bool) async {
    for _ in 0..<500 where !done() { try? await Task.sleep(for: .milliseconds(2)) }
  }
}

@MainActor @Suite struct ShopWaitingTests {
  @Test func whatAwaitsApprovalIsNeitherTakenFreeNorBoughtAgain() async throws {
    let phone = try Counterside()
    await phone.send(.buy(.window(lake)))
    await phone.send(.choseFree(lake))
    #expect(phone.cloud.given == 0)
    await phone.send(.buy(.window(lake)))
    #expect(phone.store.state.withLock { $0.bought } == [.window(lake)])
  }

  @Test func approvalForOneTheyGotFreeGivesTheFreeOneBack() async throws {
    for from in [Held.From.nights, .firstFriend] {
      let phone = try Counterside(
        nights: .init(count: 30, used: from == .nights ? 1 : 0), given: Held(lake, from))
      phone.store.state.withLock { $0.says.owned = [.window(lake)] }
      phone.shown()
      await phone.heard { phone.cloud.given == 0 }
      #expect(phone.cloud.given == 0)
      #expect(phone.shelf.has(lake))
      #expect(phone.shelf.freeToChoose == (from == .nights ? 1 : 2))
    }
  }

  @Test func whatsTheirsIsReadThoughPricesNeverCome() async throws {
    let phone = try Counterside()
    phone.store.state.withLock {
      $0.says.owned = [.window(lake)]
      $0.pricesHang = true
    }
    phone.shown()
    await phone.heard { phone.shelf.has(lake) }
    #expect(phone.shelf.has(lake))
    phone.store.state.withLock { $0.pricesHang = false }
  }

  @Test func aRefundTakesNothingBeforeTheUnlockAfterItIsHeard() async throws {
    let phone = try Counterside()
    phone.store.state.withLock { $0.says.owned = [.window(lake)] }
    phone.shown()
    await phone.heard { phone.shelf.has(lake) }
    await phone.send(.use(lake))
    phone.store.state.withLock { $0.says = AppleSays(refunded: [.window(lake)]) }
    // Heard a day after the last page was drawn.
    await phone.send(.restore)
    #expect(phone.shown(day: 5, hour: 15).window == lake)
    #expect(phone.shown(day: 6, hour: 12).window == .rooftops)
  }
}
