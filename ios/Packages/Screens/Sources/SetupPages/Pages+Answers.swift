import Pages
import Promises
import Words

extension Setup {
  static func hello(_ wayOut: Page.WayOut? = nil) -> Page {
    Page(
      .setup, .view, wayOut: wayOut, title: words.planThatFits, lead: words.whatItDoes,
      main: PageButton("begin", shared.getStarted, .main), finePrint: words.oldEnough,
      skyLight: .standing(Numbers.welcomeLight), evening: 0)
  }

  static func keepsUp(_ state: State) -> Page {
    let ticked = state.kept.keepsUp + (state.hasTrouble ? [.troubleSleeping] : [])
    return Page(
      .keepsUp, .view, wayOut: .back, step: step(2), title: words.whatKeepsYouUp,
      lead: words.chooseAll,
      parts: [
        .choices(
          id: "keeps", KeptUpBy.allCases.map { Choice($0.rawValue, words.keptUp(by: $0)) },
          chosen: Set(ticked.map(\.rawValue)), many: true)
      ],
      main: PageButton("answered", shared.continueOn, .main),
      others: [PageButton("lock-only", words.nothingElse, .quiet)], evening: state.hour(2))
  }

  static func howOften(_ state: State) -> Page {
    let answers = [
      ("often-often", words.oftenForMonths), ("often-less", words.lessThanThat),
      ("often-unsure", words.notSure),
    ]
    return Page(
      .howOften, .view, wayOut: .back, step: step(2), title: words.howOften,
      parts: answers.map { .button(PageButton($0.0, $0.1, .quiet)) }, evening: state.hour(2))
  }

  static func notTreated(_ state: State) -> Page {
    Page(
      .notTreated, .view, wayOut: .back, step: step(2), title: words.notATreatment,
      lead: words.stillLocks,
      parts: [.words(words.talkToADoctor), .rows([Row("cbt-i", words.whatIsCBTI)])],
      main: PageButton("go-on", shared.continueSetup, .main), evening: state.hour(2))
  }

  static func aboutCBTI(_ state: State) -> Page {
    let find = Row("find", words.howToFindIt, end: .leaves(.opensSite))
    return Page(
      .aboutCBTI, .list, wayOut: .back, step: step(2), title: words.aCourse,
      lead: words.whatTheCourseIs, parts: Links.findingCBTI == nil ? [] : [.rows([find])],
      main: PageButton("go-on", shared.continueSetup, .main), evening: state.hour(2))
  }

  /// There's no whole plan to keep while it can't be read.
  static func justTheLock(_ state: State, _ now: Snapshot) -> Page {
    Page(
      .justTheLock, .view, wayOut: .back, title: words.justTheLock, lead: words.leavesSleepAlone,
      parts: [.bullets([words.noPlan, words.noSleepTimes, words.urgentStillWorks])],
      main: PageButton("just-lock", words.useJustTheLock, .main),
      others: hears(now) ? [PageButton("whole-plan", words.keepWholePlan, .quiet)] : [],
      evening: state.hour(2))
  }
}
