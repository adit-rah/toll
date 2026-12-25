import Foundation
import Promises

/// Keeps iPhone's list right, and says only what iPhone's list says.
public actor Alarms: AlarmPart {
  private let clock: any AlarmClock
  private var last: Task<AlarmsHeld, Never>?

  public init(_ clock: any AlarmClock) { self.clock = clock }

  /// One at a time: two at once could each take away what the other just set.
  public func update(for snapshot: Snapshot) async -> AlarmsHeld {
    let before = last
    let clock = clock
    let task = Task {
      _ = await before?.value
      return await Self.update(clock, for: snapshot)
    }
    last = task
    return await task.value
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
