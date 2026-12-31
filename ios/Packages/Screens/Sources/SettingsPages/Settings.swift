import Foundation
import Pages
import Promises
import SetupPages
import Words

/// The fourth tab, and what iPhone lets the app use.
public enum Settings: Feature {
  public static let pages: [PageID] = [.settings, .canUse]
  public struct State: Equatable, Sendable {}

  static let words = SettingsWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    id == .canUse ? canUse(now) : settings(now)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if case .toggle("copy", let on) = input { return own(.copyNights(on)) }
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    guard case .tap(let id) = input else { return [] }
    if page == .canUse {
      guard let question = SystemQuestion(rawValue: id) else { return [] }
      // The first time, iPhone asks. After that only its own settings can change the answer.
      guard now.allowed[question] == nil else { return [.ask(.systemSettings)] }
      return now.lock.isNight ? [] : [.ask(question)]
    }
    if let added = (now.own[.addedRows] ?? []).first(where: { addedID($0) == id }) {
      return (try? OwnCommand(added.part, true)).map { [.send(.own($0))] } ?? []
    }
    return doors[id].map { [.go($0)] } ?? []
  }

  private static func addedID(_ row: AddedRow) -> String { "added." + row.part }

  private static let doors: [String: PageID] = [
    "deleting": .deleting, "apps": .lockedApps, "times": .typeTimes, "free-time": .freeTime,
    "alarm": .alarmTime, "changed": .whatsChanged, "just-lock": .justTheLock, "pause": .pause,
    "window": .windows,
    "friends": .friendSettings,
    "home": .editHome, "notifications": .notifications, "help": .helpWithSleep, "use": .canUse,
    "worked-out": .workedOut, "about": .about,
  ]

  static func settings(_ now: Snapshot) -> Page {
    func row(_ id: String, _ name: Phrase, _ value: Phrase? = nil) -> Row {
      Row(id, name, end: .opens(value))
    }
    let first: [Row] =
      switch now.deletion {
      case .notBegun: [row("deleting", words.nothingDeleted)]
      case .stillGoing, .heldElsewhere, .couldntCheck: [row("deleting", words.notAllDeleted)]
      case .done, nil: []
      }
    var nights = [
      row("apps", words.lockedApps, whatLocks(now)),
      row("times", words.sleepTimes, sleep(now)),
      row("alarm", words.alarm, now.alarm.flatMap(sayable(now))?.phrase),
      row("free-time", shared.freeTime, freeTime(now)), row("changed", words.changed),
    ]
    nights.append(
      row("pause", shared.pauseTheApp, now.pause?.waits == false ? words.paused : nil))
    var yours = [
      row("window", words.window, shared.windowName(now.window)),
      row("friends", words.friends),
    ]
    if now.own.does(.homeScreen) { yours.append(row("home", words.editHome)) }
    if !now.own.switches.isEmpty || Switches.canAskAboutFreeTime(now) {
      yours.append(row("notifications", words.notifications))
    }
    var help = [row("help", shared.helpWithSleep)]
    // Held by setup, nobody has said which they want yet.
    if !Setup.holdsLock(now) {
      let alone = now.situation.contains(.justTheLock)
      help.append(row("just-lock", words.lockOnly, alone ? words.on : words.off))
    }
    help += [
      row("use", words.permissions), row("worked-out", words.workedOut),
      row("about", words.about, now.own[.version].map { words.version($0) }),
    ]
    return Page(
      .settings, .list, title: shared.settings,
      parts: (first.isEmpty ? [] : [.rows(first)]) + [
        .smallHeading(words.yourNights), .rows(nights),
        .smallHeading(words.yours), .rows(yours),
        .smallHeading(words.helpAndPrivacy), .rows(help),
      ] + added(now), tab: .settings)
  }

  private static func added(_ now: Snapshot) -> [Part] {
    let rows = (now.own[.addedRows] ?? []).map {
      Row(addedID($0), $0.name.phrase, end: .opens(nil))
    }
    return rows.isEmpty ? [] : [.rows(rows)]
  }

  /// "Night, Study". Nothing while the lock can't lock, whatever hours it has.
  private static func whatLocks(_ now: Snapshot) -> Phrase? {
    switch now.lock.outlook {
    case .wontLock(.skipped), .wontLock(.noTimes): break
    case .wontLock: return nil
    default: break
    }
    let night = now.usual.map { !$0.byWeekday.isEmpty } == true ? [words.night.text] : []
    let all = night + now.daytime.filter(\.on).map(\.name)
    return all.isEmpty ? nil : all.joined(separator: ", ").phrase
  }

  private static func sleep(_ now: Snapshot) -> Phrase? {
    guard let asleep = now.known(.asleep), let awake = now.known(.awake), now.sayable(asleep),
      now.sayable(awake)
    else { return nil }
    return Format.range(asleep, awake).phrase
  }

  private static func freeTime(_ now: Snapshot) -> Phrase? {
    now.plan?.line(.freeTime)?.time.flatMap { now.sayable($0) ? Format.time($0).phrase : nil }
  }

  // MARK: - What it can use

  /// Only what iPhone has answered is called on or off. It never says whether reading Apple Health was
  /// refused, so that line says what was found.
  static func canUse(_ now: Snapshot) -> Page {
    // iPhone asks nothing new at night.
    func end(_ question: SystemQuestion) -> Row.End {
      now.lock.isNight && now.allowed[question] == nil ? .nothing(nil) : .opens(nil)
    }
    func row(_ question: SystemQuestion, _ name: Phrase, _ says: CanUseWords) -> Row {
      let detail =
        switch now.allowed[question] {
        case true: "\(words.on.text). \(says.on.text)."
        case false: "\(words.off.text). \(says.off.text)."
        case nil where question == .calendar && now.own[.calendarTurnedDown] == true:
          "\(words.off.text). \(says.off.text)."
        case nil: "\(says.on.text)."
        }
      return Row(
        question.rawValue, name, detail: String(detail.dropLast()).phrase, end: end(question))
    }
    func notifications() -> Row {
      if now.own.does(.faultNotes) {
        return row(.notifications, words.notificationsName, words.tellsYou)
      }
      let detail = now.allowed[.notifications].map { $0 ? words.on : words.off }
      return Row(
        SystemQuestion.notifications.rawValue, words.notificationsName,
        detail: detail, end: end(.notifications))
    }
    var rows = [
      row(.screenTime, words.screenTime, words.locksApps),
      Row(SystemQuestion.health.rawValue, words.health, detail: health(now), end: end(.health)),
      notifications(),
      row(.alarms, words.alarms, words.wakesYou(at: now.alarm.flatMap(sayable(now)))),
      row(
        .calendar, words.calendar,
        now.own.does(.earlyStarts) ? words.earlyStarts : words.countsWork),
      row(.location, words.location, words.places),
    ].filter { row in
      guard let question = SystemQuestion(rawValue: row.id) else { return true }
      return now.allowed[question] != nil || now.own.does(.asking(question))
    }
    // Each of these is asked when it's first needed, and most people never need them.
    if now.allowed[.reminders] != nil {
      rows.append(row(.reminders, words.reminders, words.addsTasks))
    }
    if now.allowed[.microphone] != nil {
      rows.append(row(.microphone, words.microphone, words.hearsTasks))
    }
    if now.allowed[.speech] != nil { rows.append(row(.speech, words.speech, words.writesTasks)) }
    let copy = now.own[.nightsCopied].map { on in
      Row("copy", words.copyNights, detail: words.copyDetail, end: Switches.end(on, now))
    }
    let opens: [Part] = now.lock.isNight ? [] : [.note(words.opensSettings)]
    let server = Part.note(words.server)
    // The switch isn't iPhone's, so it comes after the line that says the others are.
    let notes = copy.map { opens + [server, .rows([$0])] } ?? [server] + opens
    return Page(
      .canUse, .list, wayOut: .back, title: words.permissions, parts: [.rows(rows)] + notes)
  }

  private static func sayable(_ now: Snapshot) -> (TimeOfDay) -> String? {
    { now.sayable($0) ? Format.time($0) : nil }
  }

  /// Nothing while the plan can't be read, since then nobody knows what was found.
  private static func health(_ now: Snapshot) -> Phrase? {
    switch now.planState {
    case .reading, .unreadable: return nil
    case .notMade, .here:
      switch now.plan?.from {
      case .sleep(let nights) where nights > 0: return words.found(nights: nights)
      case .steps: return words.timesFromSteps
      default: return words.nothingFound
      }
    }
  }
}

/// The same answer the calendar's own page keeps, under the same name.
extension OwnKey where Value == Bool {
  fileprivate static var calendarTurnedDown: Self { .init("calendarDeclined") }
}
