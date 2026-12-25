import Foundation
import Promises
import StandIns

/// What `page-<id>` asks for, with any of a person, an hour and a lock state after it, each behind a
/// `+`: `page-tonight+night-owl+0114+locked`.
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
  /// How things stand with friends, where no tap can bring it about.
  public var friends: FriendsState?

  public enum FriendsState: String, CaseIterable, Sendable {
    case offline, joining, hung, elsewhere, looking
  }
  /// Minutes asleep last night: `slept` for a usual night, `short` for one under 5 hours.
  public var slept: Int?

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
      } else if People.all.contains(where: { $0.id == word }) {
        person = word
      } else if let time = Self.time(word) {
        self.time = time
      } else if word == "friday" {
        isFriday = true
      } else if word == "no-alarms" {
        hasNoAlarms = true
      } else if word == "alarm" {
        hasAlarm = true
      } else if word == "sleepy" {
        isSleepy = true
      } else if let state = State(rawValue: word) {
        self.state = state
      } else if let friends = FriendsState(rawValue: word) {
        self.friends = friends
      } else {
        return nil
      }
    }
  }

  private static func time(_ word: String) -> TimeOfDay? {
    guard word.count == 4, let number = Int(word), number >= 0, number / 100 < 24, number % 100 < 60
    else { return nil }
    return TimeOfDay(number / 100, number % 100)
  }

  public var made: Person {
    var made = People.all.first { $0.id == person } ?? People.losesTrack
    made.sleepyByDay = isSleepy
    return made
  }

  public enum State: String, CaseIterable, Sendable {
    /// A phone with nothing set up, allowed or hung yet.
    case new
    case access, apps, times, broken, open, skipped, paused, away, due, locked, early, morning
    case overdue, waiting, unlocked, urgent
    /// The morning after a lock that came 14 minutes late.
    case late

    /// What the lock is made to say. `new` is a whole phone, not only its lock.
    func lock(at now: Date) -> LockState {
      let then = now.addingTimeInterval(-600)
      let soon = now.addingTimeInterval(300)
      return switch self {
      case .new, .access: .notSetUp(.access)
      case .apps: .notSetUp(.apps)
      case .times: .notSetUp(.times)
      case .broken: .broken(.accessOff)
      case .open, .late: .open
      case .skipped: .skipped
      case .paused: .paused(.chosen, until: nil)
      case .away: .away
      case .due: .due
      case .locked: .locked(Locked(since: then))
      case .early: .locked(Locked(since: then, early: true, undoUntil: soon))
      case .morning: .locked(Locked(since: then, morning: true))
      case .overdue: .overdue(since: then)
      case .waiting: .waiting(opens: soon)
      case .unlocked: .unlocked(.fiveMinutes, locksAgain: soon)
      case .urgent: .unlocked(.urgent, locksAgain: soon)
      }
    }
  }
}
