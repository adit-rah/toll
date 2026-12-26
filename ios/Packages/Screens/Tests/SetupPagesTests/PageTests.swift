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
    #expect(robot.opens == [.tonight, .howSleepWorks, .goodnight, PageID("ask-invite")])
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
        "This is when you usually sleep.", "From your last 28 nights in Apple Health.",
        "Use these times", "Change the times", "Fall asleep", "11:40 pm", "Wake up", "7:00 am",
        "Apps will lock at 11:10 pm, 30 minutes before.",
      ])
    #expect(Setup.page(.foundTimes, state, now).step?.text == "4 of 8")
    let plan = Setup.page(.firstPlan, state, now)
    #expect(plan.says.starts(with: ["Here’s your plan.", "Start tonight", "How sleep works"]))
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

  /// Another page opens it long after setup, and then it isn't a step of anything.
  @Test func howToAddTheWidgetIsAStepOnlyDuringSetup() {
    var now = Snapshot.standIn(allowed: [.screenTime: true])
    #expect(
      Setup.page(.widgetSteps, Setup.start(.firstPlan, now), now).step?.text == "8 of 8")
    var kept = SetupKept()
    kept.finished = true
    now.own[.setup] = kept
    #expect(Setup.page(.widgetSteps, Setup.start(.widgetSteps, now), now).step == nil)
    // Finished with the step before, and still in setup.
    #expect(Setup.page(.widgetSteps, Setup.start(.widget, now), now).step?.text == "8 of 8")
  }

  @Test func theLineAboutAgeIsUnderTheFirstButton() {
    #expect(Setup.hello().finePrint?.text == "By continuing, you confirm you’re 18 or older.")
  }

  @Test func howToFindTheCourseShowsOnceItHasAnAddress() {
    let has = Setup.aboutCBTI.others.contains { $0.id == "find" }
    #expect(has == (Links.findingCBTI != nil))
  }
}
