import Foundation
import Promises

/// Every sentence the plan can give, with times filled in.
public enum PlanWords {
  public static func time(_ time: TimeOfDay) -> String {
    if time.minutes == 0 { return "midnight" }
    if time.minutes == 720 { return "noon" }
    let hour = (time.hour + 11) % 12 + 1
    let minute = time.minute < 10 ? "0\(time.minute)" : "\(time.minute)"
    return "\(hour):\(minute) \(time.hour < 12 ? "am" : "pm")"
  }

  static func length(_ minutes: Int) -> String {
    let hours = minutes / 60
    let rest = minutes % 60
    let hourWords = hours == 1 ? "1 hour" : "\(hours) hours"
    if hours == 0 { return "\(rest) minutes" }
    return rest == 0 ? hourWords : "\(hourWords) \(rest) minutes"
  }

  /// Why a line is there and has its time.
  public static func reason(_ line: PlanLine) -> Phrase {
    switch line.reason {
    case .beforeSleep(let minutes):
      Phrase("\(length(minutes)) before you usually fall asleep")
    case .beforeBed(let minutes): Phrase("\(length(minutes)) before you get into bed")
    case .beforeLock(let minutes):
      switch line.kind {
      case .freeTime: Phrase("Your only free time")
      case .reminder: Phrase("You lose track of time")
      default: Phrase("\(length(minutes)) before the lock")
      }
    case .afterWaking: Phrase("Soon after you wake up")
    case .usualWaking: Phrase("When you usually wake up")
    case .theyChose: Phrase("The time you chose")
    case .theyAddedIt: Phrase("You added it")
    case .timeTheyGave: Phrase("The time you gave")
    case .fromSteps: Phrase("From when your steps stop and start")
    case .tonightOnly: Phrase("For tonight")
    }
  }

  /// The line that has no time, and the one for someone who can't get outside.
  public static func goOutside(_ line: PlanLine, curtains: Bool) -> Phrase {
    if curtains { return Phrase("Open the curtains") }
    return line.time.map { Phrase("Go outside by \(time($0))") }
      ?? Phrase("Go outside once it’s light")
  }
}

/// What an offer's sentences are filled in from.
struct OfferContext {
  var name: String
  var lock: TimeOfDay
  var asleep: TimeOfDay?
  var weeks = 2
  var wantsMore = false
  var alarm = false
  var night: Night?
  /// Tonight's own usual lock, which another night's may not match.
  var tonightLock: TimeOfDay?
  /// The usual hours now, and as a yes would leave them.
  var before: UsualHours?
  var after: UsualHours?
  /// When apps lock tonight if the question gets no answer.
  var lockIfNothing: TimeOfDay?
  /// Set only when they've given the alarm a time of its own.
  var alarmAt: TimeOfDay?
  var weekendLater = 0
  var eventEnd: TimeOfDay?
  var eventStart: TimeOfDay?
  var wakesLater = 0
  var calendar: Calendar
}

extension PlanWords {
  private static func day(of lock: Date, _ context: OfferContext) -> String {
    let night = Night(containing: lock, in: context.calendar)
    return days[night.weekday(in: context.calendar) - 1]
  }

  private static let days = [
    "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
  ]

  /// Said only when it rounds to at least an hour.
  private static func about(_ minutes: Int) -> String? {
    guard minutes >= 45 else { return nil }
    let hours = (minutes + 30) / 60
    return hours == 1 ? "1 hour" : "\(hours) hours"
  }

  private static func weeks(_ count: Int) -> String { count == 1 ? "1 week" : "\(count) weeks" }

  /// The nights a yes moves to another time than the one the question names.
  private static func otherNights(than named: TimeOfDay, _ context: OfferContext) -> [String] {
    guard let before = context.before, let after = context.after else { return [] }
    var moved: [Int: TimeOfDay] = [:]
    for (day, held) in after.byWeekday
    where held.lock != named && held.lock != before.byWeekday[day]?.lock {
      moved[day] = held.lock
    }
    var said: [String] = []
    if let friday = moved[6], moved[7] == friday {
      said.append("On Friday and Saturday, at \(time(friday)).")
      moved[6] = nil
      moved[7] = nil
    }
    return said
      + moved.sorted { $0.key < $1.key }.map { "On \(days[$0.key - 1])s, at \(time($0.value))." }
  }

  private static func joined(_ sentences: [String?]) -> String? {
    let said = sentences.compactMap { $0 }
    return said.isEmpty ? nil : said.joined(separator: " ")
  }

  static func offer(_ change: PlanChange, _ context: OfferContext) -> OfferWords {
    func usuallyAsleep(_ asleep: TimeOfDay) -> String {
      "For 2 weeks you’ve usually fallen asleep around \(time(asleep)). Your lock is at \(time(context.lock))."
    }
    let keep = Phrase("Keep \(time(context.lock))")
    func words(_ title: String, _ detail: String?, _ accept: String, _ no: Phrase = keep)
      -> OfferWords
    {
      OfferWords(
        title: Phrase(title), detail: detail.map { Phrase($0) }, accept: Phrase(accept), keep: no)
    }
    func at(_ date: Date) -> String { time(TimeOfDay(of: date, in: context.calendar)) }
    switch change {
    case .earlier(let lock):
      let why =
        context.wantsMore
        ? "You wanted more sleep, and last week went well." : "Last week went well."
      return words(
        "Lock at \(time(lock)) from now on?",
        joined(["\(why) Go to bed when you feel sleepy."] + otherNights(than: lock, context)),
        "Lock at \(time(lock))")
    case .lockSooner(let lock):
      return words(
        "Lock at \(time(lock)) from now on?",
        joined([context.asleep.map(usuallyAsleep)] + otherNights(than: lock, context)),
        "Lock at \(time(lock))")
    case .goBack(let lock):
      var detail = "Your apps have locked earlier for \(weeks(context.weeks))."
      if let asleep = context.asleep {
        detail += " You still fall asleep around \(time(asleep))."
      }
      return words(
        "Go back to locking at \(time(lock))?",
        joined([detail] + otherNights(than: lock, context)), "Go back to \(time(lock))")
    case .lockLater(let lock):
      return words(
        "Move your lock to \(time(lock))?",
        joined([context.asleep.map(usuallyAsleep)] + otherNights(than: lock, context)),
        "Move it to \(time(lock))")
    case .oneWeekday(let weekday, let lock):
      let day = days[(weekday + 6) % 7]
      return words(
        "Lock later on \(day)s?", "Your last 3 \(day)s have run later.",
        "Lock at \(time(lock)) on \(day)s")
    case .weekends(let lock, let unlock):
      return words(
        "Lock later on Friday and Saturday?",
        joined([
          about(context.weekendLater).map { "You sleep about \($0) later on those nights." },
          "Apps will lock at \(time(lock)) and unlock at \(time(unlock)).",
        ]),
        "Lock at \(time(lock))")
    case .steadyMornings(let wake, let weekendWake):
      let detail = about(context.wakesLater).map { "You wake up about \($0) later on weekends." }
      return words(
        "When would you like to wake up?", detail,
        "\(time(wake)), or \(time(weekendWake)) on weekends", Phrase("Keep it like this"))
    case .earlyStart(let span):
      var detail = context.eventStart.map { "You have something at \(time($0)) tomorrow." }
      // Only true if the alarm rings when the apps open.
      if context.alarm,
        context.alarmAt.map({ $0 == TimeOfDay(of: span.unlock, in: context.calendar) })
          != false
      {
        detail = detail.map { $0 + " Apps unlock when your alarm rings." }
      }
      return words(
        "Lock at \(at(span.lock)) and wake at \(at(span.unlock))?", detail, "Yes, for tonight",
        Phrase("Keep my usual times"))
    case .lateEvent(let lock):
      // Tomorrow's early start is named too, since this question takes the place of that one.
      let said = [
        context.eventEnd.map { "You have an event until \(time($0))." },
        context.eventStart.map { "You have something at \(time($0)) tomorrow." },
        context.lockIfNothing.map { "If you do nothing, apps lock at \(time($0))." },
      ].compactMap { $0 }
      let detail = said.isEmpty ? nil : said.joined(separator: " ")
      // "Keep" is tonight's own lock, which may not be the usual one.
      let kept = context.lockIfNothing ?? context.tonightLock ?? context.lock
      return words(
        "Lock at \(at(lock)) tonight?", detail, "Lock at \(at(lock))",
        Phrase("Keep \(time(kept))"))
    case .clocksChange(let lock):
      let first = Night(containing: lock, in: context.calendar)
      let from = first == context.night ? "tonight" : day(of: lock, context)
      return words(
        "Clocks go forward on Sunday.",
        "\(context.name) can move your lock 15 minutes earlier each night from \(from). Your wake-up time stays.",
        "Move it in small steps", Phrase("Keep my times"))
    }
  }
}
