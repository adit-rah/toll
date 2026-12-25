import Foundation

@testable import Lock

func calendar(_ zone: String) -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
  return calendar
}

func date(
  _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, _ second: Int = 0,
  in zone: String = "Europe/London"
) -> Date {
  calendar(zone).date(
    from: DateComponents(
      year: year, month: month, day: day, hour: hour, minute: minute, second: second))
    ?? .distantPast
}

func time(_ hour: Int, _ minute: Int = 0) -> ClockTime { ClockTime(hour: hour, minute: minute) }

/// 10:30 pm to 7:00 am, the spec's example night.
let usual = TimeWindow(start: time(22, 30), end: time(7))

let london = calendar("Europe/London")

let homePlace = Place(
  id: PlaceID("home"), name: "Home", latitude: 51.5, longitude: -0.12, radiusMeters: 150)
let libraryPlace = Place(
  id: PlaceID("library"), name: "Library", latitude: 51.52, longitude: -0.13, radiusMeters: 150)

func sleepBlock(_ window: TimeWindow = usual, place: PlaceID? = homePlace.id) -> Block {
  Block(
    id: BlockID("sleep"), name: "Sleep", kind: .sleep, place: place, schedule: .everyDay(window),
    apps: Data([1]), appCount: 4)
}

/// 9 to 5 on weekdays at the library.
func studyBlock() -> Block {
  Block(
    id: BlockID("study"), name: "Study", kind: .study, place: libraryPlace.id,
    schedule: WeeklySchedule(rules: [
      .init(days: Weekday.weekdays, window: TimeWindow(start: time(9), end: time(17)))
    ]),
    apps: Data([2]), appCount: 3)
}

/// Set up with the Sleep block at Home, home or not as asked.
func setUp(home isHome: Bool? = true, at: Date = date(2026, 11, 17, 20)) -> SavedLock {
  var state = SavedLock()
  state.places = [homePlace]
  state.blocks = [sleepBlock()]
  if let isHome { state.presence[homePlace.id] = Presence(isInside: isHome, at: at) }
  return state
}

/// One boot, monotonic seconds equal to wall seconds unless a test moves the wall clock.
func boot(_ wall: Date, shift: TimeInterval = 0, id: String = "boot") -> MonotonicInstant {
  MonotonicInstant(bootID: id, seconds: wall.timeIntervalSinceReferenceDate - shift)
}

@discardableResult
func run(
  _ state: inout SavedLock, _ wall: Date, _ cause: ReconcileCause = .foreground,
  monotonic: MonotonicInstant? = nil, calendar: Calendar = london
) -> Effects {
  Engine.reconcile(
    &state, wall: wall, monotonic: monotonic ?? boot(wall), calendar: calendar, cause: cause)
}

func apply(_ command: LockAction, _ state: inout SavedLock, _ now: Date) -> CommandError? {
  Engine.act(command, on: &state, now: now, calendar: london)
}

func arrive(_ state: inout SavedLock, _ place: Place = homePlace, _ at: Date, inside: Bool = true) {
  state.presence[place.id] = Presence(isInside: inside, at: at)
}

extension SavedLock {
  /// The night's own pauses (D136), where the pool every block shared used to be.
  var nightSupply: UnlockSupply {
    get { supply(BlockID("sleep")) }
    set { supplies[BlockID("sleep")] = newValue }
  }
}

// A block or place whose id a test doesn't name. The app makes ids; the lock only takes them.

extension Block {
  init(
    name: String, kind: Kind, place: PlaceID?, schedule: WeeklySchedule, apps: Data?,
    appCount: Int = 0, isOn: Bool = true
  ) {
    self.init(
      id: BlockID(UUID().uuidString), name: name, kind: kind, place: place, schedule: schedule,
      apps: apps, appCount: appCount, isOn: isOn)
  }
}

extension Place {
  init(name: String, latitude: Double, longitude: Double, radiusMeters: Double) {
    self.init(
      id: PlaceID(UUID().uuidString), name: name, latitude: latitude, longitude: longitude,
      radiusMeters: radiusMeters)
  }
}

/// The lock's own state in a file of its own, as a host keeps it in one with more.
struct LockStore: StatePort {
  let url: URL
  var coordinatedRead: @Sendable (URL) -> FileContents = { CoordinatedFile.contents($0) }

  init(url: URL) { self.url = url }

  private var file: StateFile<SavedLock> {
    var file = StateFile<SavedLock>(
      url: url,
      read: { data in
        guard
          let (state, lost) = try? DecodeReport.collect({
            try LockJSON.decoder.decode(SavedLock.self, from: data)
          })
        else { return .init(state: SavedLock(), schema: nil, current: 1) }
        return .init(state: state, schema: 1, current: 1, lost: lost)
      },
      encode: { try? LockJSON.encoder.encode($0) })
    file.coordinatedRead = coordinatedRead
    return file
  }

  func load() -> SavedLock { loadIfReadable() ?? SavedLock() }
  func loadIfReadable() -> SavedLock? { file.loadIfReadable() }

  func update<T>(
    _ body: (inout SavedLock, StateAccess) -> T, written: (T, StateAccess) -> Void
  ) -> Stored<T>? {
    file.update(now: { Date() }, body, written: written)
  }
}
