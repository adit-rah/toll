import Promises

extension Health {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .tap("done"): return [.close]
    case .choose("conditions", let id):
      if let one = Condition(rawValue: id) { state.conditions.formSymmetricDifference([one]) }
    case .choose("signs", let id):
      if let one = HealthSign(rawValue: id) { state.signs.formSymmetricDifference([one]) }
    // Only that there was one, never which.
    case .tap("some"): return checked("yes", now) + [.go(.testsOff)]
    case .tap("skip"): return checked("skip", now) + [.close]
    case .tap("none"):
      return checked("no", now) + [.close]
    case .tap("change"): return [.go(.healthCheck)]
    case .tap("signs-set"):
      var kept = now.own[.health] ?? HealthKept()
      kept.askedSigns = true
      kept.fromCheck = false
      let ticked = HealthSign.allCases.filter(state.signs.contains).map(\.rawValue)
      return [tell(ticked)] + kept.saving + [.go(.seeADoctor)]
    case .tap("no-signs"):
      // The plan isn't told "no": that would answer the health check too, which nobody has asked.
      var kept = now.own[.health] ?? HealthKept()
      kept.askedSigns = true
      return kept.saving + [.close]
    case .tap("notes"): return [.go(.doctorNotes)]
    case .toggle, .type, .tap("share"): return changeNotes(input, &state, now)
    default: break
    }
    return []
  }

  private static func mayClear(_ now: Snapshot) -> Bool {
    !now.situation.contains(.healthCaution) || now.own[.health]?.fromCheck == true
  }

  /// What they said about their nights still holds, whatever they say here.
  private static func checked(_ answer: String, _ now: Snapshot) -> [PageStep] {
    guard mayClear(now) else { return [] }
    var kept = now.own[.health] ?? HealthKept()
    kept.fromCheck = answer != "no"
    return [tell([answer])] + kept.saving
  }

  private static func tell(_ answers: [String]) -> PageStep {
    .send(.plan(.told(question: PlanQuestion.health.rawValue, answers: answers)))
  }
}
