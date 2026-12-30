import Foundation
import Promises

extension Sunday {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    let steps = steps(input, on: page, state, now)
    // The page it goes to is drawn from this moment. The tab may have been open since before.
    if steps.contains(where: { if case .go = $0 { true } else { false } }) {
      state.offer = now.offer?.id
    }
    return steps
  }

  private static func steps(
    _ input: PageInput, on page: PageID, _ state: State, _ now: Snapshot
  ) -> [PageStep] {
    // Once apps are locked, a phone left face up goes dark.
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    if page == .sleep { return row(input) }
    // A page left open while the lock came has nothing to send.
    if now.lock.isNight { return [] }
    let looking = Looking(now)
    switch page {
    case .sunday:
      if looking.quiet { return input == .tap("close") ? done(looking) + [.close] : [] }
      return first(input, looking)
    case .sundayWeek: return input == .tap("next") ? [.go(afterWeek(looking))] : []
    case .sundayUnlocks: return unlocks(input, looking)
    case .sundayAwake:
      guard case .choose(_, let answer) = input else { return [] }
      return [tell(.awakeLonger, answer), .go(looking.asksUnlocks ? .sundayUnlocks : .sundayNext)]
    case .sundayNext: return next(input, state.offer, looking)
    case .sundayDone:
      if input == .tap("month") { return [.go(.month)] }
      return input == .tap("close") ? [.close] : []
    case .dayTwentyEight: return afternoons(input, looking)
    case .weekTwelve:
      if input == .tap("change") { return [.go(.offer)] }
      return input == .tap("keep") ? [.close] : []
    case .month: return input == .tap("close") ? [.close] : []
    case .askUnlocks:
      guard case .choose(_, let answer) = input else { return [] }
      return [tell(.unlockedOften, answer), answer == "keep" ? .close : .go(.nightLock)]
    case .askSooner:
      guard case .choose(_, let answer) = input else { return [] }
      return [tell(.sooner, answer), .close]
    case .notWorking: return notWorking(input)
    default: return []
    }
  }

  private static func row(_ input: PageInput) -> [PageStep] {
    guard case .tap(let id) = input else { return [] }
    switch id {
    case "plan": return [.go(.yourPlan)]
    case "so-far": return [.go(.planSoFar)]
    case "how": return [.go(.howSleepWorks)]
    case "reviews": return [.go(.sunday)]
    case "tests": return [.go(.tests)]
    case "today": return [.go(.whereTodayWent)]
    case "help": return [.go(.helpWithSleep)]
    case "day-28": return [.go(.dayTwentyEight)]
    case "week-12": return [.go(.weekTwelve)]
    case "month": return [.go(.month)]
    case "notes": return [.go(.doctorNotes)]
    default: return []
    }
  }

  private static func first(_ input: PageInput, _ looking: Looking) -> [PageStep] {
    switch input {
    case .tap("next"):
      return [.go(ReviewPages.freeWeek(looking) == nil ? afterWeek(looking) : .sundayWeek)]
    // The first Sunday: the lock's time, and nothing else.
    case .choose(_, "right"): return done(looking) + [.go(.sundayDone)]
    case .choose(_, "early"), .choose(_, "late"): return done(looking) + [.go(.nightLock)]
    default: return []
    }
  }

  private static func afterWeek(_ looking: Looking) -> PageID {
    looking.asksAwake ? .sundayAwake : looking.asksUnlocks ? .sundayUnlocks : .sundayNext
  }

  private static func unlocks(_ input: PageInput, _ looking: Looking) -> [PageStep] {
    guard case .choose(_, let answer) = input else { return [] }
    let told = tell(.unlockedOften, answer)
    // The lock's own page has both its time and its apps.
    return answer == "keep"
      ? [told, .go(.sundayNext)] : [told] + done(looking) + [.go(.nightLock)]
  }

  private static func next(_ input: PageInput, _ shown: UUID?, _ looking: Looking)
    -> [PageStep]
  {
    switch input {
    case .choose(_, "yes"): return answer(true, shown, looking)
    case .choose(_, "keep"):
      var kept = looking.kept
      kept.keptPlan = looking.night
      return keep(kept) + answer(false, shown, looking)
    case .choose(_, "enough"): return [tell(.enough, "yes")] + answer(false, shown, looking)
    case .choose(_, "broken"), .tap("broken"): return done(looking) + [.go(.notWorking)]
    case .tap("offer"): return done(looking) + [.go(.offer)]
    case .tap("done"): return done(looking) + [.go(.sundayDone)]
    case .tap("use"):
      return [.send(.plan(.set(.justTheLock, true)))] + asked(looking) + [.go(.sundayDone)]
    case .tap("plan"): return asked(looking) + [.go(.sundayNext)]
    default: return []
    }
  }

  private static func answer(_ yes: Bool, _ shown: UUID?, _ looking: Looking) -> [PageStep] {
    guard let offer = looking.change else { return [] }
    // Another offer than the page was opened on is one they haven't read.
    guard offer.id == shown else { return [.close] }
    return [.send(.plan(.answer(offer.id, yes: yes)))] + done(looking) + [.go(.sundayDone)]
  }

  private static func afternoons(_ input: PageInput, _ looking: Looking) -> [PageStep] {
    guard case .choose(_, let answer) = input else { return [] }
    let told = tell(.afternoons, answer)
    switch answer {
    case "tired":
      // Still tired after 4 weeks of enough sleep is for a doctor.
      let rested = looking.now.facts.value(.sleptSevenForFourWeeks, at: looking.now.now) == true
      return [told, .go(rested ? PageID("see-a-doctor") : .notWorking)]
    case "awake": return [told, looking.month == nil ? .close : .go(.month)]
    default:
      var kept = looking.kept
      kept.keptPlan = looking.night
      return keep(kept) + [told, .go(.sundayDone)]
    }
  }

  private static func notWorking(_ input: PageInput) -> [PageStep] {
    guard case .choose(_, let answer) = input else { return [] }
    switch answer {
    case "cant": return [tell(.notWorking, "tooEarly"), .go(.sundayDone)]
    case "mornings", "apps": return [.go(.nightLock)]
    case "days": return [.go(.somethingChanged)]
    case "awake": return [tell(.notWorking, "awake"), .close]
    default: return []
    }
  }

  private static func tell(_ question: PlanQuestion, _ answer: String) -> PageStep {
    .send(.plan(.told(question: question.rawValue, answers: [answer])))
  }

  private static func done(_ looking: Looking) -> [PageStep] {
    [tell(.reviewed, "")]
  }

  private static func asked(_ looking: Looking) -> [PageStep] {
    var kept = looking.kept
    kept.justTheLockAsked = true
    return keep(kept)
  }

  private static func keep(_ kept: SundayKept) -> [PageStep] {
    (try? OwnCommand(OwnState.sundayPart, kept)).map { [.send(.own($0))] } ?? []
  }
}
