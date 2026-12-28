import Foundation
import Promises
import Synchronization
import Testing

@testable import Start
@testable import StartKeepers

/// iPhone, as far as places go.
final class Sense: PlaceSensing {
  struct State {
    var access = PlaceAccess.always
    var inside: Bool? = true
    var watched: SavedPlace?
    var watches = 0
    /// iPhone takes a while to say where they are.
    var isSlow = false
  }
  let state = Mutex(State())

  func access() async -> PlaceAccess { state.withLock { $0.access } }
  func ask(always: Bool) async -> PlaceAccess { await access() }
  func here(roughly: Bool) async -> (latitude: Double, longitude: Double)? {
    if state.withLock({ $0.isSlow }) { try? await Task.sleep(for: .milliseconds(50)) }
    return (43.65, -79.38)
  }
  /// A circle just set has nothing to say yet.
  func watch(_ place: SavedPlace?) async {
    state.withLock {
      if let place, $0.watched != place { $0.inside = nil }
      $0.watched = place
      $0.watches += 1
    }
  }
  func isInside() async -> Bool? {
    if state.withLock({ $0.isSlow }) { try? await Task.sleep(for: .milliseconds(50)) }
    return state.withLock { $0.inside }
  }
  func newID() -> UUID { UUID() }
}

@MainActor private struct Life {
  let sense = Sense()
  let lock: MadeLock
  let keeper: PlaceKeeper
  let calendar: Calendar
  /// A Tuesday at 6 pm.
  var now: Date {
    get { box.now }
    nonmutating set { box.now = newValue }
  }
  var sky: [SkyPlace] { box.sky }
  private let box = Box()

  private final class Box {
    var sky: [SkyPlace] = []
    var now = Date(timeIntervalSince1970: 1_798_585_200)
  }

  init() async {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    self.calendar = calendar
    lock = MadeLock(calendar)
    let box = box
    keeper = PlaceKeeper(
      sense, clock: { box.now },
      keepSky: { place, _ in
        box.sky.append(place)
        return true
      })
    await lock.begin(with: .nothing, nights: [], at: now)
    let usual = UsualHours(every: .init(lock: TimeOfDay(23), unlock: TimeOfDay(7)))
    _ = await lock.send(.setUsual(usual), at: now)
  }

  func order(_ order: PlaceOrder) async throws -> PartAnswer? {
    await look()
    return await keeper.carryOut(.own(try OwnCommand(PlaceOrder.part, order)), at: now)
  }

  func look() async {
    keeper.look(Started(lock: lock), snapshot())
    await keeper.settled()
  }

  func offered() -> [String] {
    var shown = snapshot()
    keeper.fill(&shown)
    return shown.places.map(\.name)
  }

  private func snapshot() -> Snapshot {
    Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), sky: SkyPlace(of: calendar.timeZone)
    )
  }

  /// Whether apps are shut at half past eleven that night.
  func locksAtNight() async -> Bool {
    let night = now.addingTimeInterval(5.5 * 3600)
    await lock.look(at: night)
    return lock.status(at: night).isLocked
  }
}

@MainActor @Test func awayFromHomeAppsDontLock() async throws {
  let life = await Life()
  #expect(try await life.order(.setHome(name: "Home")) == .done)
  #expect(life.lock.rules().onlyAtHome)
  #expect(life.lock.places().map(\.isHome) == [true])
  life.sense.state.withLock { $0.inside = false }
  await life.look()
  #expect(await life.locksAtNight() == false)
}

@MainActor @Test func atHomeAppsLock() async throws {
  let life = await Life()
  _ = try await life.order(.setHome(name: "Home"))
  #expect(await life.locksAtNight())
}

/// Permission taken back, or cut to "while using", after iPhone last said they were away.
@MainActor @Test(arguments: [PlaceAccess.refused, .whileOpen, .notAsked])
func takingItBackLocksAsOnAnyNight(_ access: PlaceAccess) async throws {
  let life = await Life()
  _ = try await life.order(.setHome(name: "Home"))
  life.sense.state.withLock { $0.inside = false }
  await life.look()
  life.sense.state.withLock { $0.access = access }
  await life.look()
  #expect(life.sense.state.withLock { $0.watched } == nil)
  #expect(await life.locksAtNight())
}

@MainActor @Test func homeIsOfferedToADaytimeLockOnlyWhileItsWatched() async throws {
  let life = await Life()
  #expect(life.offered().isEmpty)
  _ = try await life.order(.setHome(name: "Home"))
  #expect(life.offered() == ["Home"])
  _ = try await life.order(.onlyAtHomeOff)
  #expect(life.offered().isEmpty)
}

@MainActor @Test func turningItOffForgetsHome() async throws {
  let life = await Life()
  _ = try await life.order(.setHome(name: "Home"))
  #expect(try await life.order(.onlyAtHomeOff) == .done)
  #expect(!life.lock.rules().onlyAtHome)
  #expect(life.lock.places().isEmpty)
  #expect(life.sense.state.withLock { $0.watched } == nil)
}

@MainActor @Test func theSkyKeepsACityAndNotWhereTheyAre() async throws {
  let life = await Life()
  #expect(try await life.order(.skyHere) == .done)
  let sky = try #require(life.sky.first)
  #expect(sky.city == "Toronto")
  #expect(sky.latitude != 43.65 && sky.longitude != -79.38)
  #expect(sky.corrected)
}

/// The circle watched until now is the old one, and they're outside it.
@MainActor @Test func settingHomeSomewhereElseDoesntCountAsAway() async throws {
  let life = await Life()
  _ = try await life.order(.setHome(name: "Home"))
  life.sense.state.withLock { $0.inside = false }
  await life.look()
  var old = try #require(life.lock.places().first)
  old.latitude += 1
  _ = await life.lock.send(.savePlace(old), at: life.now)
  life.sense.state.withLock { $0.watched = old }
  _ = try await life.order(.setHome(name: "Home"))
  #expect(await life.locksAtNight())
}

@MainActor @Test func twoTapsKeepOneHome() async throws {
  let life = await Life()
  life.sense.state.withLock { $0.isSlow = true }
  life.lock.isSlow.withLock { $0 = true }
  async let first = life.order(.setHome(name: "Home"))
  async let second = life.order(.setHome(name: "Home"))
  _ = try await (first, second)
  #expect(life.lock.places().count == 1)
  _ = try await life.order(.onlyAtHomeOff)
  #expect(life.lock.places().isEmpty)
}

@MainActor @Test func turningItOffWhileHomeIsBeingReadLeavesItOff() async throws {
  let life = await Life()
  life.sense.state.withLock { $0.isSlow = true }
  let setting = Task { try await life.order(.setHome(name: "Home")) }
  try await Task.sleep(for: .milliseconds(10))
  _ = try await life.order(.onlyAtHomeOff)
  _ = try await setting.value
  #expect(!life.lock.rules().onlyAtHome)
  #expect(life.lock.places().isEmpty)
}

/// Delete everything stops iPhone watching once the parts have forgotten.
@MainActor @Test func nothingIsWatchedAfterForgetComesBack() async throws {
  let life = await Life()
  let home = SavedPlace(
    id: UUID(), name: "Home", latitude: 43.65, longitude: -79.38, meters: 150,
    isHome: true)
  _ = await life.lock.send(.savePlace(home), at: life.now)
  _ = await life.lock.send(.setRules(NightRules(unlocksAWeek: 3, onlyAtHome: true)), at: life.now)
  life.sense.state.withLock { $0.isSlow = true }
  let looking = Task { await life.look() }
  try await Task.sleep(for: .milliseconds(10))
  await life.keeper.forget()
  life.sense.state.withLock { $0.watched = nil }
  await looking.value
  try await Task.sleep(for: .milliseconds(100))
  #expect(life.sense.state.withLock { $0.watched } == nil)
}

/// The lock believes where someone was for a day. An app that stays in memory says it again.
@MainActor @Test func stillAwayTheNextDayIsStillAway() async throws {
  let life = await Life()
  _ = try await life.order(.setHome(name: "Home"))
  life.sense.state.withLock { $0.inside = false }
  await life.look()
  life.now += 23 * 3600
  await life.look()
  life.now += 2 * 3600
  #expect(await life.locksAtNight() == false)
}

@MainActor @Test func onlyOnceThatRanOutIsNotCalledOn() async {
  let life = await Life()
  life.sense.state.withLock { $0.access = .notAsked }
  await life.look()
  var snapshot = Snapshot(
    now: life.now, calendar: life.calendar, lock: life.lock.status(at: life.now),
    sky: SkyPlace(of: life.calendar.timeZone))
  snapshot.allowed[.location] = true
  life.keeper.fill(&snapshot)
  #expect(snapshot.allowed[.location] == nil)
}
