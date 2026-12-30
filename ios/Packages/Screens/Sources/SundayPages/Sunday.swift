import Foundation
import Promises
import Words

/// The weekly review, the Sleep tab, "Something isn't working" and the question about falling asleep
/// sooner. Every answer changes the plan, or the next page says why not.
public enum Sunday: Feature {
  public static let pages: [PageID] = [
    .sleep, .sunday, .sundayWeek, .sundayAwake, .sundayUnlocks, .sundayNext, .sundayDone,
    .askSooner, .askUnlocks, .notWorking,
    .dayTwentyEight, .weekTwelve, .month,
  ]

  /// Each of these is a question or a sleep time, or follows one.
  private static let quietlyEmpty: Set<PageID> = [
    .sundayWeek, .sundayAwake, .sundayUnlocks, .sundayNext, .askSooner, .askUnlocks,
    .dayTwentyEight,
    .weekTwelve,
  ]

  public struct State: Equatable, Sendable {
    /// The plan's offer as it was when these pages were opened: the only one they answer.
    var offer: UUID?
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State {
    State(offer: now.offer?.id)
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = SundayWords()
    let looking = Looking(now)
    if id == .sleep { return SleepPages.page(looking, words) }
    // Nothing about the plan is looked over once apps are locked.
    if now.lock.isNight { return ReviewPages.nothing(id, words) }
    if looking.quiet, quietlyEmpty.contains(id) { return ReviewPages.nothing(id, words) }
    switch id {
    case .sunday: return ReviewPages.first(looking, words)
    case .sundayWeek: return ReviewPages.week(id, looking, words)
    case .sundayUnlocks: return ReviewPages.unlocks(looking, words)
    case .sundayAwake: return ReviewPages.awake(looking, words)
    case .sundayNext: return ReviewPages.next(looking, words)
    case .sundayDone: return ReviewPages.done(looking, words)
    case .askSooner: return OtherPages.sooner(looking, words)
    case .askUnlocks: return OtherPages.unlocks(looking, words)
    case .dayTwentyEight: return LookingBackPages.dayTwentyEight(looking, words)
    case .weekTwelve: return LookingBackPages.weekTwelve(looking, words)
    case .month: return LookingBackPages.month(looking, words)
    default: return OtherPages.notWorking(looking, words)
    }
  }
}
