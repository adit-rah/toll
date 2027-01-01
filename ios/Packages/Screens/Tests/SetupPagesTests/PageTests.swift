import PlanEngine
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import SetupPages

@Suite struct PageTests {
  @Test func theWordsPass() {
    #expect(WordCheck.findings(in: SetupWords.self).isEmpty)
  }

  @Test func theRobotFindsNothing() {
    // Everyone else is in the test of all pages, which takes a minute.
    let few = [People.cantStopThinking, People.insomnia, People.shiftWorker]
    let robot = Robot(Setup.self, at: few.flatMap(Moments.of))
    #expect(robot.faults.sorted() == [])
    #expect(robot.opens == [.tonight, .goodnight, PageID("ask-invite")])
  }

  /// The ids are the plan's. One it doesn't know would be dropped in silence.
  @Test func thePlanKnowsEveryAnswer() {
    #expect(KeptUpBy.allCases.map(\.rawValue) == KeepsUp.allCases.map(\.rawValue))
  }

  /// The pictures' own cases.
  @Test func thePictures() {
    let now = Snapshot.standIn(allowed: [.screenTime: true])
    let state = Setup.start(.firstPlan, now)
    #expect(
      Setup.page(.foundTimes, state, now).says == [
        "This is when\nyou usually sleep.", "From your last 28 nights in Apple Health.",
        "Use these times", "Change the times", "Fall asleep", "11:40 pm", "Wake up", "7:00 am",
        "Apps lock 30 min before you sleep, at 11:10 pm.",
      ])
    #expect(Setup.page(.foundTimes, state, now).step?.text == "3 of 5")
    let plan = Setup.page(.firstPlan, state, now)
    #expect(plan.says.starts(with: ["Here’s your plan.", "Start tonight"]))
    // How sleep works is on Sleep, and no longer on the plan.
    #expect(!plan.says.contains("How sleep works") && plan.says.contains("Your day"))
    #expect(plan.says.contains("11:10 pm to 7:00 am") && plan.says.contains("6 apps lock"))
    let steps = Setup.page(.widgetSteps, state, now)
    #expect(steps.says.suffix(2) == ["Apps lock at", "11:10 pm"])
  }

  @Test func theWindowInUseIsShownAsChosen() {
    var now = Snapshot.standIn(allowed: [.screenTime: true])
    now.window = .openSea
    let page = Setup.page(.firstWindow, Setup.start(.firstWindow, now), now)
    #expect(
      page.parts.contains {
        if case .windows(_, _, chosen: .openSea, _) = $0 { true } else { false }
      })
  }

  @Test func whileAppsAreLockedTheWindowPageSaysWhyAndOffersNoWindow() {
    let since = Snapshot.standIn(at: .init(23, 10)).now
    let now = Snapshot.standIn(at: .init(23, 30), state: .locked(Locked(since: since)))
    let page = Setup.page(.firstWindow, Setup.start(.firstWindow, now), now)
    #expect(page.title?.text.hasPrefix("Apps locked until") == true)
    #expect(page.parts.isEmpty && page.main?.id == "home")
  }

  @Test func eachStepSaysItsNumberAndTheEveningIsLaterAtEach() {
    let now = Snapshot.standIn(allowed: [.screenTime: true])
    let state = Setup.start(.setup, now)
    let steps: [(PageID, String?, Double)] = [
      (.setup, nil, 0), (.firstWindow, "1 of 5", 0), (.keepsUp, "2 of 5", 0.25),
      (.howOften, "2 of 5", 0.25), (.notTreated, "2 of 5", 0.25), (.aboutCBTI, "2 of 5", 0.25),
      (.typeTimes, "3 of 5", 0.5), (.foundTimes, "3 of 5", 0.5), (.intoBed, "3 of 5", 0.5),
      (.whichApps, "4 of 5", 0.75), (.noAccess, "4 of 5", 0.75), (.firstPlan, "5 of 5", 1),
    ]
    for (id, count, hour) in steps {
      let page = Setup.page(id, state, now)
      #expect(page.step?.text == count && page.evening == hour, "\(id)")
    }
    #expect(Setup.page(.setup, state, now).skyLight == .standing(2))
  }

  /// Tonight opens it on the second evening. It isn't a step of setup.
  @Test func theWidgetIsOfferedAfterSetupAndNeverInIt() {
    var now = Snapshot.standIn(allowed: [.screenTime: true])
    var kept = SetupKept()
    kept.finished = true
    now.own[.setup] = kept
    var state = Setup.start(.widgetOffer, now)
    let offer = Setup.page(.widgetOffer, state, now)
    #expect(offer.step == nil && offer.title?.text.hasSuffix("to your Home Screen.") == true)
    #expect(offer.main?.label.text == "Show me how")
    #expect(Setup.tap(.tap("show-widget"), on: .widgetOffer, &state, now) == [.go(.widgetSteps)])
    #expect(Setup.tap(.tap("skip-widget"), on: .widgetOffer, &state, now) == [.close])
    #expect(Setup.tap(.tap("home"), on: .widgetSteps, &state, now) == [.close])
    #expect(Setup.page(.widgetSteps, state, now).step == nil)
  }

  @Test func theLineAboutAgeIsUnderTheFirstButton() {
    #expect(Setup.hello().finePrint?.text == "By continuing, you confirm you’re 18 or older.")
  }

  @Test func howToFindTheCourseShowsOnceItHasAnAddress() {
    let state = Setup.State(kept: SetupKept(), hasTrouble: true)
    let has = !Setup.aboutCBTI(state).parts.isEmpty
    #expect(has == (Links.findingCBTI != nil))
  }

  @Test func thePlansButtonDoesNotWaitForItsTicks() async {
    let phone = await StartTests.atThePlan(typed: true, 19)
    #expect(phone.drawn.pinsMain && phone.drawn.main?.id == "start")
    #expect(!phone.rows.contains { $0.id == "how-sleep-works" })
  }
}
