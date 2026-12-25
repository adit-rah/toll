import Foundation
import Promises

/// What a page may say about the next alarm.
public enum NextAlarm: Sendable, Equatable {
  /// The plan doesn't say, and iPhone lists none.
  case unknown
  case noAlarm
  /// iPhone listed it, for this moment.
  case on(Date)
  /// It's wanted, and nothing shows that iPhone will ring.
  case setYourOwn(Date, AlarmsHeld.Trouble)
}

extension Snapshot {
  public var nextAlarm: NextAlarm {
    guard let times = WakeTimes(self) else {
      let held = allowed[.alarms] == false ? nil : facts.value(.alarmsHeld, at: now)
      return held?.rings.first { $0 > now }.map { .on($0) } ?? .unknown
    }
    return times.next.map(standing) ?? .noAlarm
  }

  /// Nil with no nap under way.
  public var napAlarm: NextAlarm? { WakeTimes(self)?.nap.map(standing) }

  private func standing(_ ring: Date) -> NextAlarm {
    let held = facts.value(.alarmsHeld, at: now)
    // Turned off since iPhone was last read.
    if allowed[.alarms] == false { return .setYourOwn(ring, .notAllowed) }
    if held?.rings.contains(ring) == true { return .on(ring) }
    if allowed[.alarms] == nil, held == nil { return .setYourOwn(ring, .notAsked) }
    return .setYourOwn(ring, held?.trouble ?? .notSet)
  }
}
