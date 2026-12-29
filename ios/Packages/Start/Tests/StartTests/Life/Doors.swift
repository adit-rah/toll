import Alarm
import Foundation
import Promises
import SleepRecord
import Start

/// Apple Health, as far as the app sees it: nothing until it's asked for and allowed.
struct SimSleep: SleepReading {
  let iPhone: SimPhone
  func ask() async { iPhone.set { $0.askedSleep = !$0.refuses } }
  func nights(at now: Date) async -> [SleepDay]? {
    iPhone.state.withLock { $0.askedSleep ? $0.slept.filter { $0.wake <= now } : nil }
  }
  func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

struct SimPlaces: PlaceSensing {
  let iPhone: SimPhone
  func access() async -> PlaceAccess { iPhone.state.withLock { $0.placeAccess } }
  func ask(always: Bool) async -> PlaceAccess {
    iPhone.set { $0.placeAccess = $0.refuses ? .refused : always ? .always : .whileOpen }
    return await access()
  }
  func here(roughly: Bool) async -> (latitude: Double, longitude: Double)? {
    let allowed = await access()
    guard allowed == .always || allowed == .whileOpen else { return nil }
    return iPhone.state.withLock { $0.isHome } ? (43.65, -79.38) : (45.50, -73.57)
  }
  func watch(_ place: SavedPlace?) async {}
  func isInside() async -> Bool? { iPhone.state.withLock { $0.isHome } }
  func newID() -> UUID { UUID() }
}

struct SimClock: AlarmClock {
  let iPhone: SimPhone
  func isAllowed() async -> Bool? { iPhone.state.withLock { !$0.refuses && !$0.refusesAlarms } }
  func held() async -> [HeldAlarm]? { iPhone.state.withLock { Array($0.alarms.values) } }
  func set(_ alarm: SetAlarm) async -> Bool {
    guard await isAllowed() == true else { return false }
    iPhone.set { $0.alarms[alarm.id] = HeldAlarm(id: alarm.id, rings: alarm.rings) }
    return true
  }
  func cancel(_ id: UUID) async { iPhone.set { $0.alarms[id] = nil } }
}
