import Alarm
import CalendarDays
import EarlyStartsPages
import Foundation
import Promises
import TheDay
import Words

/// What was said about the calendar, so that neither is said again.
public struct CalendarAnswers: Codable, Sendable, Equatable {
  /// "No thanks", before iPhone was ever asked.
  public var declined: Bool
  /// The page that asks came up by itself, in an earlier version. Kept so its file still reads whole.
  public var offered: Bool
  /// The Monday named by the full week that was read and put away.
  public var saidWeek: Night?

  public init(declined: Bool = false, offered: Bool = false, saidWeek: Night? = nil) {
    self.declined = declined
    self.offered = offered
    self.saidWeek = saidWeek
  }

  public init(from decoder: any Decoder) throws {
    let from = try decoder.container(keyedBy: CodingKeys.self)
    declined = try from.decodeIfPresent(Bool.self, forKey: .declined) ?? false
    offered = try from.decodeIfPresent(Bool.self, forKey: .offered) ?? false
    saidWeek = try from.decodeIfPresent(Night.self, forKey: .saidWeek)
  }
}

extension DayKeeper {
  private static let longestEventSeconds: TimeInterval = 16 * 3600

  public var alsoTakes: [String] { [OwnState.calendarPart, OwnState.calendarSaidPart] }

  public func calendarTimes(_ now: Snapshot) -> (lastEnd: Date?, firstStart: Date?)? {
    // Taken away, nothing read before may go on being offered.
    if phone?.allowed == false {
      firstStart = nil
      return (nil, nil)
    }
    guard let phone, phone.allowed == true,
      let span = EventTimes.asked(at: now.now, in: now.calendar)
    else { return nil }
    let events = phone.busy(span).map { EventTime(start: $0.start, end: $0.end) }
    let times = EventTimes(of: events, at: now.now, in: now.calendar)
    firstStart = times.firstStart
    return (times.lastEnd, times.firstStart)
  }

  func readFirstStart(at now: Date, in calendar: Calendar) async {
    guard let phone, phone.allowed == true,
      let span = EventTimes.asked(at: now, in: calendar)
    else {
      firstStart = nil
      return
    }
    let events = await phone.busyAhead(span).map { EventTime(start: $0.start, end: $0.end) }
    firstStart = EventTimes(of: events, at: now, in: calendar).firstStart
  }

  /// The time alone, for the pages and messages that give it as their reason. Only while it's
  /// tomorrow's: after midnight it's today's, and the words say "tomorrow".
  func sayFirstStart(_ snapshot: inout Snapshot) {
    let calendar = snapshot.calendar
    guard phone?.allowed == true, let firstStart,
      let midnight = calendar.dateInterval(of: .day, for: snapshot.now)?.end,
      calendar.isDate(firstStart, inSameDayAs: midnight)
    else { return }
    let parts = calendar.dateComponents([.hour, .minute], from: firstStart)
    snapshot.facts[FactKey<TimeOfDay>("tomorrow.firstStart")] = Fact(
      TimeOfDay(parts.hour ?? 0, parts.minute ?? 0), source: .told, asOf: snapshot.now,
      ends: midnight)
  }

  /// Each day of this week, Monday first, from its first start to its last end.
  public func tellsPlan(_ now: Snapshot) -> [PlanCommand] {
    if phone?.allowed == false { return [.calendarWeek([])] }
    guard let phone, phone.allowed == true else { return [] }
    let today = now.calendar.startOfDay(for: now.now)
    let sinceMonday = (now.calendar.component(.weekday, from: today) + 5) % 7
    let days: [DateInterval] = (0..<7).compactMap { offset in
      guard
        let day = now.calendar.date(byAdding: .day, value: offset - sinceMonday, to: today),
        let whole = now.calendar.dateInterval(of: .day, for: day)
      else { return nil }
      let events = phone.busy(whole).filter {
        $0.start >= whole.start && $0.duration < Self.longestEventSeconds
      }
      guard let first = events.map(\.start).min(), let last = events.map(\.end).max() else {
        return nil
      }
      return DateInterval(start: first, end: last)
    }
    return [.calendarWeek(days)]
  }

  /// What the pages need of the answers.
  func writeAnswers(into own: inout OwnState) {
    readAnswers()
    own.calendarDeclined = answers?.declined
    own.calendarSaidWeek = answers?.saidWeek
  }

  /// False when the command is another part's.
  func carryOutAnswer(_ command: OwnCommand) -> Bool {
    if let declined = command.read(as: Bool.self, for: OwnState.calendarPart) {
      keep { $0.declined = declined }
      return true
    }
    if let week = command.read(as: Night.self, for: OwnState.calendarSaidPart) {
      keep { $0.saidWeek = week }
      return true
    }
    return false
  }

  private func keep(_ change: (inout CalendarAnswers) -> Void) {
    readAnswers()
    guard var new = answers else { return }
    change(&new)
    answers = new
    answersFile?.keep(new)
  }

  /// A file that can't be read yet is asked again, and until it can be, nothing is offered.
  private func readAnswers() {
    guard answers == nil else { return }
    switch answersFile?.read() {
    case .none, .some(.none): answers = CalendarAnswers()
    case .kept(let kept): answers = kept
    case .unread: return
    }
  }
}
