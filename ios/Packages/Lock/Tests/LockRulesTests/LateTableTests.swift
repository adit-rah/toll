import Foundation
import Promises
import Testing

@testable import LockRules

/// Every command, and how long it may have waited. It's refused as late only where this table says so. In
/// all other cases it does what the same command does when it's given now.
struct LateTableTests {
  enum Late: Sendable {
    case never
    /// From this many seconds on.
    case after(TimeInterval)
    /// Once the night that was ahead or going on has ended.
    case nightOver
    /// When the night they were in isn't the one that's locked.
    case otherNight
    /// Once that lock's hours of the day are over.
    case dayOver
  }
  static let id = UUID()
  static let day = DaytimeLock(
    id: id, name: "", weekdays: Set(1...7), from: .init(16), to: .init(17))
  static let hours = UsualHours(every: .init(lock: .init(22, 40), unlock: .init(6, 30)))
  static let place = SavedPlace(
    id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)

  private static func evening(_ hour: Int, _ minute: Int = 0) throws -> Date {
    try Lived().date(7, hour, minute)
  }
  static func table() throws -> [(LockCommand, Late)] {
    let apps = AppChoice(data: Data([3]), count: 2)
    return [
      (.choose(apps), .never), (.refresh(apps), .never), (.setUsual(hours), .never),
      (.setRules(NightRules(unlocksAWeek: 2)), .never), (.saveDaytime(day), .never),
      (.deleteDaytime(id), .never), (.savePlace(place), .never), (.deletePlace(place.id), .never),
      (.deleteEverything, .never), (.pause(.away, until: nil), .never), (.resume, .never),
      (.undo(from: .app), .never), (.endEarlyLock, .never),
      (.unlock(.urgent), .after(300)), (.unlock(.fiveMinutes), .after(360)),
      (.unlockForHelp, .after(3600)),
      (.lockNow(from: .app), .after(601)), (.lockAgain, .after(601)),
      (.imUp, .otherNight),
      (.lockLater(try evening(23, 50)), .nightOver),
      (.turnIn(try evening(22), with: id), .nightOver),
      (.tonight(Span(lock: try evening(22), unlock: try evening(30))), .nightOver),
      (.skipTonight, .nightOver), (.useUsualTonight, .nightOver), (.keepLocked, .nightOver),
      (.skipDaytimeToday(id), .dayOver), (.unskipDaytime(id), .dayOver),
    ]
  }

  /// When they tapped, on the 7th. Locked from 11:10 pm to 7 am, and 4 to 5 pm by day.
  static let taps = [
    (14, 0), (15, 59), (16, 30), (16, 59), (21, 0), (23, 9), (23, 40), (30, 30), (30, 59),
  ]
  static let waits: [TimeInterval] = [
    2, 59, 60, 61, 299, 300, 359, 360, 600, 601, 3599, 3600, 3 * 3600, 11 * 3600,
  ]

  @Test(arguments: taps) func onlyWhereTheTableSaysSo(hour: Int, minute: Int) throws {
    let start = try Lived.setUp()
    start.send(.saveDaytime(Self.day))
    let tapped = try start.date(7 + hour / 24, hour % 24, minute) + 30
    start.use(to: tapped)
    let morning = try start.date(8, 7)
    let (dusk, five) = (try start.date(7, 23, 10), try start.date(hour < 17 ? 7 : 8, 17))
    for wait in Self.waits {
      let before = Lived(copying: start)
      before.use(to: tapped + wait)
      let (now, isNight) = (before.now, before.book.night != nil)
      for (command, late) in try Self.table() {
        let isLate =
          switch late {
          case .never: false
          case .after(let seconds): wait >= seconds
          case .nightOver: wait >= 60 && now >= morning
          case .otherNight: wait >= 60 && isNight && tapped < dusk
          case .dayOver:
            wait >= 60 && now >= five
          }
        let (one, other) = (Lived(copying: before), Lived(copying: before))
        let answer = LockRun(one.phone, in: one.calendar, asked: tapped)
          .wake(.app, command, id: UUID(), at: now)?.answer
        let same = other.ask(isLate ? nil : command)
        let what: Comment = "\(command), \(Int(wait)) s after \(hour):\(minute)"
        if isLate {
          #expect(answer?.refusal == .tooLate, what)
        } else {
          #expect(answer?.refusal == same?.refusal, what)
        }
        // Their minute counts from the tap too.
        let hasOpened = command == .unlock(.fiveMinutes) && !isLate && wait >= 60
        #expect(one.isShut == (other.isShut && !hasOpened) && one.broken() == nil, what)
        #expect(one.book.night?.span == other.book.night?.span, what)
      }
    }
  }
}
