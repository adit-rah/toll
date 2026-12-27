import Foundation
import Promises
import Synchronization
import Testing

@testable import Start
@testable import StartKeepers

/// iPhone, as far as places go.
private final class Sense: PlaceSensing {
  struct State {
    var access = PlaceAccess.always
    var inside: Bool? = true
    var watched: SavedPlace?
  }
  let state = Mutex(State())

  func access() async -> PlaceAccess { state.withLock { $0.access } }
  func ask(always: Bool) async -> PlaceAccess { await access() }
  func here(roughly: Bool) async -> (latitude: Double, longitude: Double)? { (43.65, -79.38) }
  func watch(_ place: SavedPlace?) async { state.withLock { $0.watched = place } }
  func isInside() async -> Bool? { state.withLock { $0.inside } }
  func newID() -> UUID { UUID() }
}

@MainActor private struct Life {
  let sense = Sense()
  let lock: MadeLock
  let keeper: PlaceKeeper
  let calendar: Calendar
  /// A Tuesday at 6 pm.
  var now = Date(timeIntervalSince1970: 1_798_585_200)
  var sky: [SkyPlace] { box.sky }
  private let box = Box()

  private final class Box { var sky: [SkyPlace] = [] }

  init() async {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    self.calendar = calendar
    lock = MadeLock(calendar)
    let box = box
    let clock = now
    keeper = PlaceKeeper(
      sense, clock: { clock },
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
