import Foundation
import Promises

/// Keeps iPhone's list right, and says only what iPhone's list says.
public actor Alarms: AlarmPart {
  private let clock: any AlarmClock
  private var last: Task<AlarmsHeld, Never>?
  private var deletedAt: Date?

  public init(_ clock: any AlarmClock) { self.clock = clock }

  /// One at a time: two at once could each take away what the other just set.
  public func update(for snapshot: Snapshot) async -> AlarmsHeld {
    let before = last
    let clock = clock
    // Read before everything was deleted, so it still asks for alarms nobody has any more.
    // Only for a while: someone may set their iPhone's clock back later.
    if let deletedAt, snapshot.now <= deletedAt,
      snapshot.now > deletedAt.addingTimeInterval(-Numbers.oldSnapshotMinutes * 60)
    {
      return AlarmsHeld(rings: [])
    }
    let task = Task {
      _ = await before?.value
      return await Self.update(clock, for: snapshot)
    }
    last = task
    return await task.value
  }

  /// For "Delete everything". Whatever was still being set is waited for and goes too, and nothing read
  /// before this sets one again. False when iPhone still lists one, so that it's tried again.
  public func deleteAll(at now: Date) async -> Bool {
    deletedAt = now
    let before = last
    let clock = clock
    let task = Task {
      _ = await before?.value
      for alarm in await clock.held() ?? [] where SetAlarm.isOurs(alarm.id) {
        await clock.cancel(alarm.id)
      }
      return AlarmsHeld(rings: [])
    }
    last = task
    _ = await task.value
    return await clock.held()?.contains { SetAlarm.isOurs($0.id) } == false
  }

  private static func update(_ clock: any AlarmClock, for snapshot: Snapshot) async -> AlarmsHeld {
    let allowed = await clock.isAllowed()
    let have = await clock.held() ?? []
    guard let times = WakeTimes(snapshot) else {
      return AlarmsHeld(rings: allowed == true ? snapshot.rings(in: have) : [])
    }
    await match(times, have, on: clock, mayAdd: allowed == true)
    let held = allowed == true ? await clock.held() ?? [] : []
    let rings = times.covered(by: held)
    return AlarmsHeld(rings: rings, trouble: trouble(times, rings, allowed: allowed))
  }

  /// Sets each new alarm before the old one goes. When iPhone refuses one, the old alarm of that day
  /// stays: a wrong time wakes someone and none doesn't.
  private static func match(
    _ times: WakeTimes, _ have: [HeldAlarm], on clock: any AlarmClock, mayAdd: Bool
  ) async {
    let wanted = times.alarms()
    var refused: Set<Int?> = []
    for alarm in wanted {
      let same = have.first { $0.id == alarm.id }
      if let same, same.isRinging || same.rings == alarm.rings { continue }
      if alarm.spare, refused.contains(alarm.weekday) { continue }
      if mayAdd {
        if same != nil { await clock.cancel(alarm.id) }
        if await clock.set(alarm) { continue }
      }
      if !alarm.spare { refused.insert(alarm.weekday) }
    }
    let ids = Set(wanted.map(\.id))
    for alarm in have where SetAlarm.isOurs(alarm.id) && !alarm.isRinging {
      if !ids.contains(alarm.id), !refused.contains(times.weekday(of: alarm)) {
        await clock.cancel(alarm.id)
      }
    }
  }

  private static func trouble(_ times: WakeTimes, _ rings: [Date], allowed: Bool?)
    -> AlarmsHeld.Trouble?
  {
    guard !times.moments.allSatisfy(rings.contains) else { return nil }
    return switch allowed {
    case nil: .notAsked
    case false?: .notAllowed
    case true?: .notSet
    }
  }
}

extension TimeOfDay {
  init(of date: Date, in calendar: Calendar) {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    self.init(parts.hour ?? 0, parts.minute ?? 0)
  }
}

extension Snapshot {
  func next(_ time: TimeOfDay) -> Date? {
    calendar.nextDate(
      after: now, matching: DateComponents(hour: time.hour, minute: time.minute),
      matchingPolicy: .nextTime)
  }

  /// When iPhone's own list rings next, read from the list alone.
  func rings(in held: [HeldAlarm]) -> [Date] {
    let ours = held.filter { SetAlarm.isOurs($0.id) && !$0.isRinging }
    return ours.compactMap { alarm in
      switch alarm.rings {
      case .once(let date): return date > now ? date : nil
      case .weekly(let day, let time):
        let parts = DateComponents(hour: time.hour, minute: time.minute, weekday: day)
        return calendar.nextDate(after: now, matching: parts, matchingPolicy: .nextTime)
      case .next(let time): return next(time)
      case nil: return nil
      }
    }.sorted()
  }
}
