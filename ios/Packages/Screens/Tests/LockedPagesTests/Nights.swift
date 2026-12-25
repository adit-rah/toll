import Foundation
import Promises
import StandIns

/// 1:14 am, apps locked since 11:00 pm until 7:00 am, unless a test says otherwise.
func night(
  _ state: LockState? = nil, apps: Int = 6, left: Int? = 3, rules: Int? = 3,
  tonight: Changed? = nil, daytime: TimeInterval? = nil, noTimer: Bool = false,
  noSpan: Bool = false, after seconds: TimeInterval = 0
) -> Snapshot {
  var now = Snapshot.standIn(at: TimeOfDay(1, 14))
  let start = now.now
  now.now = start.addingTimeInterval(seconds)
  now.rules.unlocksAWeek = rules
  let span = Span(lock: start.addingTimeInterval(-8040), unlock: start.addingTimeInterval(20760))
  now.lock = LockStatus(
    state ?? .locked(Locked(since: span.lock)), span: noSpan ? nil : span, apps: apps,
    unlocksLeft: left, version: 1, tonight: tonight,
    daytime: daytime.map {
      [DaytimeOn(id: UUID(), name: "Study", until: start.addingTimeInterval($0))]
    } ?? [], hasNoTimerToLock: noTimer)
  return now
}

/// 2 in the afternoon, with only a daytime lock on.
func afternoon() -> Snapshot {
  var now = Snapshot.standIn(at: TimeOfDay(14, 0))
  let until = now.now.addingTimeInterval(10_800)
  now.lock = LockStatus(
    .locked(Locked(since: now.now.addingTimeInterval(-3600))),
    span: Span(lock: now.now.addingTimeInterval(-3600), unlock: until), apps: 4, unlocksLeft: 3,
    version: 1, daytime: [DaytimeOn(id: UUID(), name: "Study", until: until)])
  return now
}
