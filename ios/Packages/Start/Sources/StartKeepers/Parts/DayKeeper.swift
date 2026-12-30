import CalendarDays
import DayPages
import Foundation
import Promises
import SavedFiles
import Start
import TheDay
import TheDayDevice
import Words

/// Which calendar is work, today's events in it as times alone, and the 10-minute timer.
public final class DayKeeper: Keeper, MadePart {
  public let part = DayCommand.part
  public var changed: () -> Void = {}
  public var planShouldHear: () -> Void = {}
  let phone: (any DayPhone)?
  let answersFile: AnswersFile<CalendarAnswers>?
  /// Nil until the file has been read.
  var answers: CalendarAnswers?
  private let file: AnswersFile<DayKept>?
  private var held = DayKept()
  private var isRead = false
  /// Said while the file couldn't be opened. `held` is only that until then.
  private var waiting: [(command: DayCommand, at: Date)] = []
  private var now: (time: Date, calendar: Calendar)?
  /// The calendar is asked at most once a minute, because pages are drawn far more often.
  private var seen: (at: Date, picked: Picked?, calendars: [NamedCalendar], busy: [DateInterval])?

  public convenience init(_ context: PartContext) {
    #if canImport(AlarmKit) && canImport(EventKit)
      self.init(context, phone: PhoneDay(title: TimerWords.isUp(.current)))
    #else
      self.init(context, phone: nil)
    #endif
  }

  /// Four weeks of the calendar, looked through once a day for how often someone starts early.
  private var starts: (day: Date, usual: UsualHours, often: Bool)?

  public init(_ context: PartContext, phone: (any DayPhone)?) {
    self.phone = phone
    file = context.kept.flatMap { AnswersFile(.day, kept: $0, files: context.files) }
    answersFile = context.kept.flatMap {
      AnswersFile(.calendarAnswers, kept: $0, files: context.files)
    }
    phone?.changed = { [weak self] in
      self?.seen = nil
      self?.starts = nil
      self?.firstStart = nil
      self?.planShouldHear()
    }
  }

  public func fill(_ snapshot: inout Snapshot) {
    now = (snapshot.now, snapshot.calendar)
    let allowed = phone?.allowed
    shown = .some(allowed)
    if let allowed { snapshot.allowed[.calendar] = allowed }
    write(into: &snapshot.own)
    if startsEarlyOften(snapshot) { snapshot.own[OwnKey<Bool>("startsEarlyOften")] = true }
    sayGaps(&snapshot)
    sayFirstStart(&snapshot)
  }

  /// When the calendar's first thing tomorrow starts, as last read. Held here and saved nowhere.
  var firstStart: Date?

  /// Nobody can change these without leaving the app, and they're read again when they're back.
  public func readAhead(at now: Date, in calendar: Calendar) async {
    await phone?.readAhead()
    // No page waits long for it. One that's there already is told when the answer is another.
    if let shown, shown != phone?.allowed { phone?.changed() }
    await readFirstStart(at: now, in: calendar)
  }
  /// What the last page was given.
  private var shown: Bool??

  private func startsEarlyOften(_ now: Snapshot) -> Bool {
    guard let phone, phone.allowed == true, let usual = now.usual else { return false }
    let day = now.calendar.startOfDay(for: now.now)
    if let starts, starts.day == day, starts.usual == usual { return starts.often }
    guard let from = now.calendar.date(byAdding: .day, value: -28, to: day) else { return false }
    let often = EarlyStarts.often(
      phone.busy(DateInterval(start: from, end: day)), usual: usual, before: now.now,
      in: now.calendar)
    starts = (day, usual, often)
    return often
  }

  /// Today's free gaps, for the one line on the Home Screen, with what its two buttons send.
  private func sayGaps(_ snapshot: inout Snapshot) {
    let gaps = Gap.today(snapshot)
    guard !gaps.isEmpty, let start = try? OwnCommand(part, DayCommand.startTimer),
      let notNow = try? OwnCommand(part, DayCommand.notNow)
    else { return }
    let ends = snapshot.calendar.dateInterval(of: .day, for: snapshot.now)?.end
    let now = snapshot.now
    func fact<V>(_ value: V) -> Fact<V> { Fact(value, source: .told, asOf: now, ends: ends) }
    snapshot.facts[FactKey<[DateInterval]>("gaps.offered")] = fact(gaps.map(\.offered))
    snapshot.facts[FactKey<[Date]>("gaps.end")] = fact(gaps.map(\.gap.end))
    snapshot.facts[FactKey<AppCommand>("gaps.start")] = fact(.own(start))
    snapshot.facts[FactKey<AppCommand>("gaps.not-now")] = fact(.own(notNow))
  }

  public func write(into own: inout OwnState) {
    writeAnswers(into: &own)
    read()
    guard isRead else { return }
    look()
    own.day = DayNow(kept: held, calendars: seen?.calendars ?? [], busy: seen?.busy ?? [])
  }

  public func ask(_ question: SystemQuestion) async -> Bool? {
    guard question == .calendar, let phone else { return nil }
    let answer = await phone.ask()
    seen = nil
    return answer
  }

  public func carryOut(_ command: AppCommand, at time: Date) async -> PartAnswer? {
    guard case .own(let asked) = command else { return nil }
    if carryOutAnswer(asked) { return .done }
    guard asked.part == part else { return nil }
    now?.time = time
    let before = held.timer
    carryOut(asked)
    // Rings at the moment the page says, or not at all.
    if held.timer != before { await phone?.ring(at: held.timer?.end) }
    return .done
  }

  public func carryOut(_ command: OwnCommand) {
    read()
    guard let now, let asked = command.read(as: DayCommand.self, for: part) else { return }
    held.carryOut(asked, at: now.time, in: now.calendar)
    if !isRead {
      waiting.append((asked, now.time))
      // For the next opening, if this one ends first. One that's broken or newer stays as it is.
      guard file?.isUnseen == true else { return }
    }
    file?.keep(held)
  }

  public func forget() {
    held = DayKept()
    isRead = false
    waiting = []
    seen = nil
    answers = nil
  }

  private func look() {
    guard let phone, phone.allowed == true, let now else {
      seen = nil
      return
    }
    if let seen, seen.picked == held.picked, (0..<60).contains(now.time.timeIntervalSince(seen.at))
    {
      return
    }
    var busy: [DateInterval] = []
    if case .calendar(let id) = held.picked,
      let day = now.calendar.dateInterval(of: .day, for: now.time)
    {
      busy = phone.busy(in: id, day)
    }
    seen = (now.time, held.picked, phone.calendars(), busy)
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead else { return }
    switch file?.read() {
    case .none, .some(.none): break
    case .kept(let kept): held = kept
    case .unread: return
    }
    isRead = true
    guard !waiting.isEmpty, let now else { return }
    // A timer that was ended can't be told from none, so all of it is said again.
    for one in waiting { held.carryOut(one.command, at: one.at, in: now.calendar) }
    waiting = []
    file?.keep(held)
  }
}
