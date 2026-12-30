import Pages
import Promises
import Words

extension Setup {
  static func hello(_ wayOut: Page.WayOut? = nil) -> Page {
    Page(
      .setup, .whole, wayOut: wayOut, title: words.planForNights, lead: words.whatItDoes,
      main: PageButton("begin", shared.getStarted, .main), finePrint: words.oldEnough)
  }

  static func keepsUp(_ state: State) -> Page {
    let ticked = state.kept.keepsUp + (state.hasTrouble ? [.troubleSleeping] : [])
    return Page(
      .keepsUp, .list, wayOut: .back, step: step(3), title: words.whatKeepsYouUp,
      lead: words.chooseAll,
      parts: [
        .choices(
          id: "keeps", KeptUpBy.allCases.map { Choice($0.rawValue, words.keptUp(by: $0)) },
          chosen: Set(ticked.map(\.rawValue)), many: true)
      ],
      main: PageButton("answered", shared.continueOn, .main),
      others: [PageButton("lock-only", words.nothingElse)])
  }

  static var howOften: Page {
    Page(
      .howOften, .above, wayOut: .back, step: step(3), title: words.howOften,
      parts: [
        .choices(
          id: "often",
          [
            Choice("often", words.oftenForMonths), Choice("less", words.lessThanThat),
            Choice("unsure", words.notSure),
          ], chosen: [], many: false)
      ])
  }

  static var notTreated: Page {
    Page(
      .notTreated, .above, wayOut: .back, step: step(3), title: words.notATreatment,
      lead: words.stillLocks, parts: [.words(words.talkToADoctor)],
      main: PageButton("go-on", shared.continueSetup, .main),
      others: [PageButton("cbt-i", words.whatIsCBTI)])
  }

  static var aboutCBTI: Page {
    Page(
      .aboutCBTI, .above, wayOut: .back, step: step(3), title: words.aCourse,
      lead: words.whatTheCourseIs, main: PageButton("go-on", shared.continueSetup, .main),
      others: Links.findingCBTI == nil ? [] : [PageButton("find", words.howToFindIt)])
  }

  /// There's no whole plan to keep while it can't be read.
  static func justTheLock(_ now: Snapshot) -> Page {
    Page(
      .justTheLock, .list, wayOut: .back, title: words.justTheLock, lead: words.leavesSleepAlone,
      parts: [.bullets([words.noPlan, words.noSleepTimes, words.urgentStillWorks])],
      main: PageButton("just-lock", words.useJustTheLock, .main),
      others: hears(now) ? [PageButton("whole-plan", words.keepWholePlan, .outline)] : [])
  }
}
