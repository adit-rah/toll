import Foundation
import Promises
import StandIns

/// What `page-<id>` asks for, with any of a person, an hour, a lock state and a health answer after it,
/// each behind a `+`: `page-tonight+night-owl+0114+locked+health-yes`.
public struct Scenario: Equatable, Sendable {
  public var page: PageID
  public var person: String = People.losesTrack.id
  /// `friday` for the evening before a Saturday, else a Wednesday.
  public var isFriday = false
  /// `no-alarms`: alarms are turned off in iPhone's settings.
  public var hasNoAlarms = false
  /// `alarm`: they chose to be woken at 7:00 am.
  public var hasAlarm = false
  /// `sleepy`: they said they fall asleep in the day.
  public var isSleepy = false
  public var time = TimeOfDay(18, 20)
  /// Nil is whatever the lock would be at that hour.
  public var state: State?
  /// Nil for never asked, or "no": a page can't tell those apart.
  public var health: Health?
  /// How things stand with friends, where no tap can bring it about.
  public var friends: FriendsState?

  /// Where someone is with a 10-day test, and with the calendar that's work.
  public var test: TestState?
  public var day: DayState?
  /// A change the plan is offering.
  public var offer: OfferState?
  public var home: HomeState?
  /// What has already happened, for pages that look back.
  public var past: PastState?
  /// What they have of the shop, and what Apple has said.
  public var shop: ShopState?

  /// Minutes asleep last night: `slept` for a usual night, `short` for one under 5 hours.
  public var slept: Int?
  /// Four tasks written the evening before the hour shown.
  public var hasTasks = false
  /// `ahead`: a big day is coming, and they've said how free time went on 3 evenings.
  public var looksAhead = false
  /// Something wrong with the app itself: `not-saved`, `file-lost` or `crashed`.
  public var snag: Snag.What?
  /// `long-ago`: apps last locked months ago.
  public var lastLockedLongAgo = false

  /// The evening it is, where it matters which.
  public var night: Night?
  /// When they usually fall asleep, instead of the person's own.
  public var asleep: TimeOfDay?
  public var window: WindowID?
  /// `snowy`: they live where roofs have snow in winter.
  public var isSnowy = false
  /// `screen-time`: iPhone has said yes to Screen Time.
  public var allowsScreenTime = false
  /// `just-lock`: they want the lock and no plan.
  public var isJustTheLock = false
  /// `one-used`: one of this week's 5-minute unlocks is used.
  public var hasUsedOne = false
  /// `later-weekends`: Friday and Saturday lock and unlock an hour later.
  public var hasLaterWeekends = false
  /// `measured-22`: their usual time comes from 22 nights.
  public var isMeasuredFor22 = false

  public init(page: PageID) { self.page = page }

  /// Nil for anything else, so a misspelled person or state is seen and not drawn as usual.
  public init?(_ name: String) {
    var words = name.split(separator: "+", omittingEmptySubsequences: false).map(String.init)
    let first = words.removeFirst()
    guard first.hasPrefix("page-"), first.count > 5 else { return nil }
    self.init(page: PageID(String(first.dropFirst(5))))
    for word in words {
      if let minutes = ["slept": 433, "short": 250][word] {
        slept = minutes
      } else if let what = [
        "not-saved": Snag.What.notSaved, "file-lost": .lost, "crashed": .crashed,
      ][
        word]
      {
        snag = what
      } else if People.all.contains(where: { $0.id == word }) {
        person = word
      } else if let time = Self.time(word) {
        self.time = time
      } else if word == "friday" {
        isFriday = true
      } else if word == "no-alarms" {
        hasNoAlarms = true
      } else if word == "tasks" {
        hasTasks = true
      } else if word == "ahead" {
        looksAhead = true
      } else if word == "alarm" {
        hasAlarm = true
      } else if word == "long-ago" {
        lastLockedLongAgo = true
      } else if word == "sleepy" {
        isSleepy = true
      } else if let state = State(rawValue: word) {
        self.state = state
      } else if let health = Health(rawValue: word) {
        self.health = health
      } else if let friends = FriendsState(rawValue: word) {
        self.friends = friends
      } else if let test = TestState(rawValue: word) {
        self.test = test
      } else if let day = DayState(rawValue: word) {
        self.day = day
      } else if let offer = OfferState(rawValue: word) {
        self.offer = offer
      } else if let home = HomeState(rawValue: word) {
        self.home = home
      } else if let past = PastState(rawValue: word) {
        self.past = past
      } else if let shop = ShopState(rawValue: word) {
        self.shop = shop
      } else if !take(moment: word) {
        return nil
      }
    }
  }

  static func time(_ word: String) -> TimeOfDay? {
    guard word.count == 4, let number = Int(word), number >= 0, number / 100 < 24, number % 100 < 60
    else { return nil }
    return TimeOfDay(number / 100, number % 100)
  }

  public var made: Person {
    var made = People.all.first { $0.id == person } ?? People.losesTrack
    made.sleepyByDay = isSleepy
    if hasLaterWeekends { made.weekendLater = 60 }
    if let asleep { made.asleep = asleep }
    if hasLaterWeekends { made.weekendLater = 60 }
    if isMeasuredFor22 { made.from = .sleep(nights: 22) }
    if isJustTheLock { made.situation.insert(.justTheLock) }
    if health != nil { made.situation.insert(.healthCaution) }
    return made
  }

  /// The answers to the health question that count as yes.
  public enum Health: String, CaseIterable, Sendable {
    case yes = "health-yes"
    case unsure = "health-unsure"
    case skip = "health-skip"
  }

  public enum State: String, CaseIterable, Sendable {
    /// A phone with nothing set up, allowed or hung yet.
    case new
    case access, apps, times, broken, open, skipped, paused, away, due, locked, early, morning
    case overdue, waiting, unlocked, urgent
    /// Locked, with this week's 5-minute unlocks used up.
    case noneLeft = "none-left"
    /// The lock works, and the plan can't be read.
    case unreadable
    /// The morning after a lock that came 14 minutes late.
    case late
    /// A daytime lock is holding, and the night's isn't.
    case daytime

    /// What the lock is made to say. `new` is a whole phone, not only its lock.
    /// In the hour before the unlock time a lock is in its last hour, as the real one says.
    func lock(at now: Date, unlocks: Date?) -> LockState {
      let isLast = unlocks.map { (0...3600).contains($0.timeIntervalSince(now)) } ?? false
      let then = now.addingTimeInterval(-600)
      let soon = now.addingTimeInterval(300)
      return switch self {
      case .new, .access: .notSetUp(.access)
      case .apps: .notSetUp(.apps)
      case .times: .notSetUp(.times)
      case .broken: .broken(.accessOff)
      case .open, .late, .unreadable: .open
      case .skipped: .skipped
      case .paused: .paused(.chosen, until: nil)
      case .away: .away
      case .due: .due
      case .locked, .noneLeft: .locked(Locked(since: then, morning: isLast))
      case .daytime: .locked(Locked(since: then))
      case .early: .locked(Locked(since: then, early: true, undoUntil: soon))
      case .morning: .locked(Locked(since: then, morning: true))
      case .overdue: .overdue(since: then)
      case .waiting: .waiting(opens: now.addingTimeInterval(38))
      case .unlocked: .unlocked(.fiveMinutes, locksAgain: soon)
      case .urgent: .unlocked(.urgent, locksAgain: soon)
      }
    }
  }
}
