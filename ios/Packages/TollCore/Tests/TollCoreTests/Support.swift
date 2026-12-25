import Foundation
import SleepModel

@testable import Lock
@testable import TollCore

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

/// What the app stamps its night records with: the bundled artifact's version, never a constant.
let stamp = ModelStamp.fixed(ModelArtifact.bundled().version)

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

/// Set up with the Sleep block at Home, home or not as asked, and the heads-up turned on: a test
/// about the offer or the choice says otherwise (D132).
func setUp(home isHome: Bool? = true, at: Date = date(2026, 11, 17, 20)) -> DuskState {
  var state = DuskState()
  state.places = [homePlace]
  state.blocks = [sleepBlock()]
  state.headsUp = true
  if let isHome { state.presence[homePlace.id] = Presence(isInside: isHome, at: at) }
  return state
}

/// One boot, monotonic seconds equal to wall seconds unless a test moves the wall clock.
func boot(_ wall: Date, shift: TimeInterval = 0, id: String = "boot") -> MonotonicInstant {
  MonotonicInstant(bootID: id, seconds: wall.timeIntervalSinceReferenceDate - shift)
}

@discardableResult
func run(
  _ state: inout DuskState, _ wall: Date, _ cause: ReconcileCause = .foreground,
  monotonic: MonotonicInstant? = nil, calendar: Calendar = london
) -> Effects {
  Engine.reconcile(
    &state, wall: wall, monotonic: monotonic ?? boot(wall), calendar: calendar, cause: cause)
}

/// Lifetime bought, as StoreKit reports it (D163).
let boughtLegacy = Command.store(
  StoreReading(entitlements: [.init(product: StoreProduct.legacy.rawValue)]))

func apply(_ command: Command, _ state: inout DuskState, _ now: Date) -> CommandError? {
  Engine.apply(command, to: &state, now: now, calendar: london)
}

func arrive(_ state: inout DuskState, _ place: Place = homePlace, _ at: Date, inside: Bool = true) {
  state.presence[place.id] = Presence(isInside: inside, at: at)
}

/// The gap as D76 shipped it, 15 minutes growing to 60 and nothing after waking: the weekly rule's
/// tests read as they were written, whatever a new install's defaults are now (#144).
let d76 = Fit(
  sleep: nil, before: .init(start: 15, target: 60), after: .init(start: 0, target: 30),
  health: false)

/// Nights with Health's sleep, one a night from `first` for `count` nights: what personal timing
/// needs to be offered and drawn (D135).
func healthNights(from first: Date = date(2026, 11, 16, 0), count: Int = 21) -> [PastNight] {
  (0..<count).compactMap { day in
    london.date(byAdding: .day, value: day, to: first).map { night in
      let onset = night.addingTimeInterval(23 * 3600)
      return PastNight(
        night: night, ran: true,
        slept: .init(onset: onset, wake: onset.addingTimeInterval(8 * 3600), minutes: 480))
    }
  }
}

extension DuskState {
  /// The night's own pauses (D136), where the pool every block shared used to be.
  var nightSupply: UnlockSupply {
    get { supply(BlockID("sleep")) }
    set { supplies[BlockID("sleep")] = newValue }
  }
}

/// This week's counts as `Week` makes them, read back from the bars Home keeps (#44).
extension HomeSnapshot {
  var nightsBlocked: Int {
    bars.filter { if case .stopped = $0.night { true } else { false } }.count
  }
  var nightsCounted: Int { nightsBlocked + bars.filter { $0.night == .missed }.count }
  var timesStopped: Int { bars.map(\.count).reduce(0, +) }
}
