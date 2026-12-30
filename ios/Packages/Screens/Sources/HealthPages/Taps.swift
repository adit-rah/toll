import Pages
import Promises

extension Health {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .tap("try-again") { return tryAgain }
    if !hears(now), !now.lock.isNight, tellsThePlan.contains(page) { return [] }
    switch input {
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .tap("done"): return [.close]
    case .choose("conditions", let id):
      if let one = Condition(rawValue: id) { state.conditions.formSymmetricDifference([one]) }
    case .choose("signs", let id):
      if let one = HealthSign(rawValue: id) { state.signs.formSymmetricDifference([one]) }
    // Only that there was one, never which.
    case .tap("some"): return [tell(.health, ["yes"]), .go(.testsOff)]
    case .tap("skip"): return [tell(.health, ["skip"]), .close]
    case .tap("none"): return [tell(.health, ["no"]), .close]
    case .tap("change"): return [.go(.healthCheck)]
    case .tap("signs-set"):
      let ticked = HealthSign.allCases.filter(state.signs.contains).map(\.rawValue)
      return [tell(.healthSigns, ticked)] + asked(now) + [.go(.seeADoctor)]
    case .tap("no-signs"):
      let next: PageStep = page == .signsWhenSleepy ? .go(.seeADoctor) : .close
      return [tell(.healthSigns, [])] + asked(now) + [next]
    case .tap("notes"): return [.go(.doctorNotes)]
    case .toggle, .type, .tap("share"): return changeNotes(input, &state, now)
    default: break
    }
    return []
  }

  private static func asked(_ now: Snapshot) -> [PageStep] {
    var kept = now.own[.health] ?? HealthKept()
    kept.askedSigns = true
    return kept.saving
  }

  private static func tell(_ question: PlanQuestion, _ answers: [String]) -> PageStep {
    .send(.plan(.told(question: question.rawValue, answers: answers)))
  }
}
