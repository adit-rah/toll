import Alarm
import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import BadNightPages

struct TodayTests {
  private func plan(_ now: Snapshot) -> Page { BadNight.page(.planForToday, .init(), now) }
  private func ids(_ now: Snapshot) -> [String] { BadNight.today(now).map(\.id) }

  @Test func itReadsAsDrawn() {
    #expect(
      plan(at(8)).read == [
        "A plan for today",
        "If you feel sleepy, don’t drive. | Driving after a bad night can be dangerous. "
          + "Coffee and naps don’t replace sleep. | Show me transit in Maps",
        "9:00 am | Go outside for 10 minutes", "10:00 am | Do your hardest task",
        "1:00 pm | Have your last coffee", "1:20 pm | Nap for 20 minutes | Only if you want to",
        "11:10 pm | Apps lock as usual | Go to bed when you feel sleepy",
        "Show this on my Home Screen", "No thanks",
      ])
  }

  @Test func someoneWhoCantGetOutIsToldTheCurtains() {
    var now = at(8)
    now.facts[.opensCurtains] = Fact(true, source: .told, asOf: now.now)
    let said = plan(now).read
    #expect(said.contains("9:00 am | Open the curtains"))
    #expect(!said.contains { $0.contains("outside") })
  }

  @Test func whatIsOverIsGone() {
    #expect(ids(at(10, 30)) == ["coffee", "nap", "lock"])
    #expect(ids(at(18)) == ["lock"])
    #expect(plan(at(18)).main?.label.text == "OK")
  }

  @Test func noNapBeforeAClearNoToTheHealthQuestion() {
    for answer in [nil, HealthAnswer.notAsked, .careful, .clear] {
      var now = at(8)
      now.facts[.healthAnswer] = answer.map { Fact($0, source: .told, asOf: now.now) }
      #expect(ids(now).contains("nap") == (answer == .clear))
      let page = BadNight.page(.nap, .init(), now)
      #expect((page.title?.text == "Take a 20\u{2011}minute nap?") == (answer == .clear))
      let naps = EveryPage(BadNight.self, at: now).steps.contains {
        $0 == .send(.evening(.nap(minutes: 20)))
      }
      #expect(naps == (answer == .clear))
    }
  }

  @Test func someoneWithTroubleSleepingNeverSeesANap() {
    var now = at(8, 0, People.insomnia)
    #expect(now.facts.value(.healthAnswer, at: now.now) == .clear)
    for situation in [Situation.troubleSleeping, .healthCaution, .justTheLock] {
      now.situation = situation
      #expect(!ids(now).contains("nap"))
      for page in EveryPage(BadNight.self, at: now).pages {
        #expect(!page.sentences.contains { $0.contains("20") })
      }
    }
  }

  @Test func theLastCoffeeIsForPeopleWhoHaveOneAndNeverLaterThanUsual() {
    #expect(!ids(at(8, 0, People.sleepsFine)).contains("coffee"))
    var now = at(8)
    let early = PlanLine(.lastCoffee, at: .init(12, 15), reason: .theyChose, byHand: true)
    now.plan = Plan(lines: [early], from: .typed)
    #expect(BadNight.today(now).first { $0.id == "coffee" }?.time?.text == "12:15\u{a0}pm")
  }

  @Test func itSaysTheAppsLockAsUsualOnlyWhenTheyDo() {
    #expect(!ids(at(8, state: .skipped)).contains("lock"))
    #expect(!ids(at(8, state: .paused(.ill, until: nil))).contains("lock"))
    #expect(!ids(at(8, state: .broken(.accessOff))).contains("lock"))
    #expect(ids(at(8)).contains("lock"))
  }

  @Test func theirAnswerIsKept() {
    let now = at(8)
    let night = Night(year: 2026, month: 12, day: 23)
    var state = BadNight.State()
    let steps = BadNight.tap(.tap("home-screen"), on: .planForToday, &state, now)
    #expect(steps.last == .go(PageID("setup-widget-steps")))
    var own = OwnState()
    for case .send(.own(let command)) in steps { _ = own.keepRoughDay(command) }
    #expect(own[.roughDay] == RoughDay(night: night, onHomeScreen: true, said: now.now))
    let other = OwnState()
    #expect(other[.roughDay] == nil)
  }

  /// iPhone can't open its own list of widgets, so without one they're shown the way.
  @Test func withNoWidgetYetTheyAreShownHowToAddOne() {
    func after(_ there: Bool?) -> PageStep? {
      var (state, now) = (BadNight.State(), at(8))
      now.allowed[.widgetGallery] = there
      return BadNight.tap(.tap("home-screen"), on: .planForToday, &state, now).last
    }
    #expect(after(nil) == .go(PageID("setup-widget-steps")))
    #expect(after(true) == .close)
  }

  @Test func theWordsKeepTheRules() {
    #expect(WordCheck.findings(in: BadNightWords.self) == [])
  }

  @Test func nothingIsWrongOnAnyPage() {
    let robot = Robot(BadNight.self)
    #expect(robot.faults.sorted() == [])
    #expect(robot.opens == [.healthSigns, .widgetSteps])
  }
}

struct NapTests {
  private let end = at(13, 40).now

  private func nap(_ state: BadNight.State, _ now: Snapshot) -> [String] {
    BadNight.page(.nap, state, now).read
  }

  @Test func itReadsAsDrawn() {
    #expect(
      nap(.init(), at(13, 20)) == [
        "Take a 20\u{2011}minute nap?",
        "Your alarm will ring at 1:40 pm. Wait until you’re fully awake before you drive.",
        "Start the 20-minute alarm", "Skip it",
      ])
  }

  @Test func afterStartingItSaysWhatIPhoneHoldsAndNothingMore() {
    var now = at(13, 20, allowed: [.alarms: true])
    var state = BadNight.State()
    let steps = BadNight.tap(.tap("start"), on: .nap, &state, now)
    #expect(steps == [.send(.evening(.nap(minutes: 20)))])
    // Before iPhone has listed it.
    let own = "Set your own alarm for 1:40 pm."
    #expect(nap(state, now) == [own, "Wait until you’re fully awake before you drive.", "OK"])
    for case .send(let command) in steps { _ = now.own.keepAlarm(command, at: now.now) }
    #expect(nap(state, now).first == own)
    now.facts[.alarmsHeld] = Fact(.init(rings: [end]), source: .told, asOf: now.now)
    #expect(
      nap(state, now) == [
        "Your alarm will ring at 1:40 pm.", "Wait until you’re fully awake before you drive.",
        "OK", "Stop the alarm",
      ])
    // Opened again, or turned off in Settings since.
    #expect(nap(.init(), now).first == "Your alarm will ring at 1:40 pm.")
    now.allowed[.alarms] = false
    #expect(nap(.init(), now).first == own)
  }

  @Test func iPhoneIsAskedFirstAndANoGivesTheTimeToSet() {
    let now = at(13, 20)
    var state = BadNight.State()
    #expect(BadNight.tap(.tap("start"), on: .nap, &state, now) == [.ask(.alarms)])
    var yes = state
    #expect(
      BadNight.tap(.answered(.alarms, true), on: .nap, &yes, now)
        == [.send(.evening(.nap(minutes: 20)))])
    #expect(BadNight.tap(.answered(.alarms, false), on: .nap, &state, now) == [])
    #expect(nap(state, now).first == "Set your own alarm for 1:40 pm.")
  }

  @Test func refusedBeforeItNeverOffersToRing() {
    let read = nap(.init(), at(13, 20, allowed: [.alarms: false]))
    #expect(read[1].hasPrefix("Set your own alarm for 1:40 pm."))
    #expect(read.suffix(2) == ["OK", "Skip it"])
  }
}
