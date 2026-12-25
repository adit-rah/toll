#if canImport(AlarmKit)
  import Alarm
  import AlarmKit
  import Foundation
  import Promises

  extension Rings {
    var schedule: AlarmKit.Alarm.Schedule {
      switch self {
      case .once(let date): .fixed(date)
      case .next(let time):
        .relative(.init(time: .init(hour: time.hour, minute: time.minute), repeats: .never))
      case .weekly(let day, let time):
        .relative(
          .init(
            time: .init(hour: time.hour, minute: time.minute),
            repeats: .weekly(Weekday(rawValue: day).map { [$0.locale] } ?? [])))
      }
    }

    /// Nil for one that wasn't set here.
    init?(_ schedule: AlarmKit.Alarm.Schedule) {
      switch schedule {
      case .fixed(let date): self = .once(date)
      case .relative(let relative):
        if case .never = relative.repeats {
          self = .next(TimeOfDay(relative.time.hour, relative.time.minute))
          return
        }
        guard case .weekly(let days) = relative.repeats, days.count == 1, let first = days.first,
          let day = Weekday.allCases.first(where: { $0.locale == first })
        else { return nil }
        self = .weekly(day.rawValue, TimeOfDay(relative.time.hour, relative.time.minute))
      @unknown default: return nil
      }
    }
  }

  /// `Calendar`'s numbers, beside the names AlarmKit takes.
  private enum Weekday: Int, CaseIterable {
    case sunday = 1
    case monday, tuesday, wednesday, thursday, friday, saturday

    var locale: Locale.Weekday {
      switch self {
      case .sunday: .sunday
      case .monday: .monday
      case .tuesday: .tuesday
      case .wednesday: .wednesday
      case .thursday: .thursday
      case .friday: .friday
      case .saturday: .saturday
      }
    }
  }
#endif
