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
  /// The first of `alarmMornings` with an alarm.
  public var nextAlarm: NextAlarm {
    guard let mornings = alarmMornings else {
      let held = allowed[.alarms] == false ? nil : facts.value(.alarmsHeld, at: now)
      return held?.rings.first { $0 > now }.map { .on($0) } ?? .unknown
    }
    for morning in mornings {
      switch morning.answer {
      case .rings(let ring): return .on(ring)
      case .none(.notAsked(let ring)): return .setYourOwn(ring, .notAsked)
      case .none(.notAllowed(let ring)): return .setYourOwn(ring, .notAllowed)
      case .none(.refused(let ring)): return .setYourOwn(ring, .notSet)
      case .none(.neverChosen), .none(.takenOut), .none(.skipped): continue
      }
    }
    return .noAlarm
  }

  /// Nil with no nap under way.
  public var napAlarm: NextAlarm? {
    WakeTimes(self)?.nap.map { nap in standing(nap).map { .setYourOwn(nap, $0) } ?? .on(nap) }
  }
}
