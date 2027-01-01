import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import PlanPages

/// The person in the pictures.
private func pictured() async -> Phone {
  var person = People.losesTrack
  person.weekendLater = 60
  let phone = await Phone(person)
  phone.allowed = [.alarms: true]
  phone.at(3, 13)
  return phone
}

@Suite struct PictureTests {
  @Test func yourPlanReadsAsDrawn() async {
    let phone = await pictured()
    let page = phone.drawn
    #expect(page.title?.text == "Your plan")
    #expect(page.lead?.text.plain == "Next: last coffee by 2:50 pm")
    #expect(
      page.rowLines.prefix(7) == [
        "7:00 am | Wake up | Alarm on. 8:00 am on weekends",
        "7:30 am | Go outside | Shown on Tonight",
        "2:50 pm | Last coffee | Shown on Tonight",
        "9:30 pm | Free time | Until 10:30 pm",
        "10:40 pm | Dim the lights | 30 minutes before the lock",
        "11:00 pm | Last reminder | You lose track of time",
        "11:10 pm | 6 apps lock | Dusk does this for you",
      ])
    #expect(page.rowLines.contains("11:40 pm | Bed when you’re sleepy | Often around this time"))
    // It's the last thing in the list, and holds no room over it.
    #expect(page.others == [])
    guard case .rows(let last)? = page.parts.last else {
      Issue.record("no rows")
      return
    }
    #expect(last.map(\.id) == ["how-sleep-works", "today", "not-working"])
    #expect(page.layout == .list)
  }

  @Test func whyCoffeeReadsAsDrawn() async {
    let phone = await pictured()
    phone.open(.why(.lastCoffee))
    let page = phone.drawn
    #expect(page.title?.text.plain == "Why 2:50 pm?")
    #expect(
      page.lead?.text.plain
        == "In 24 studies, coffee kept cutting into sleep for about 9 hours on average. How much you drink matters too."
    )
    #expect(page.texts == ["What Dusk used"])
    #expect(
      page.rowLines == [
        "When you usually fall asleep | From 25 nights in Apple Health",
        "Coffee after lunch | You told Dusk", "How sure we are", "Where this comes from",
      ])
    let values = page.rows.compactMap { row -> String? in
      if case .nothing(let value?) = row.end { value.text.plain } else { nil }
    }
    #expect(values == ["11:40 pm", "Most days", "Fair"])
    #expect(page.main == nil)
    #expect(page.buttons == ["Take it out of my plan", "Change this time"])
  }

  @Test func theFirstNightIsOnTheListAsDrawn() async {
    let phone = await pictured()
    phone.open(.planSoFar)
    #expect(phone.drawn.title?.text == "Your plan so far")
    #expect(phone.drawn.rowLines.last == "First night | January 3. Lock at 11:10 pm")
  }

  @Test func alarmOnIsSaidOnlyWhenItMayRing() async {
    let phone = await pictured()
    phone.allowed = [:]
    #expect(phone.drawn.rowLines.first == "7:00 am | Wake up | 8:00 am on weekends")
    phone.allowed = [.alarms: false]
    #expect(
      phone.drawn.rowLines.first
        == "7:00 am | Wake up | Set your own alarm for 7:00 am. 8:00 am on weekends")
  }
}

@Suite struct LockTruthTests {
  @Test func onceAppsAreLockedTheUnlockComesFirst() async {
    let phone = await Phone(People.losesTrack)
    phone.at(2, 1, 14)
    phone.lock.pretend(.locked(Locked(since: phone.now.addingTimeInterval(-7200))))
    #expect(phone.drawn.rowLines.first == "7:00 am | Apps unlock")
    #expect(!phone.drawn.rowLines.joined().contains("apps lock"))
    #expect(!phone.drawn.rowLines.joined().contains("11:10"))
    #expect(phone.drawn.lead == nil)
  }

  @Test(arguments: [
    LockState.broken(.accessOff), .paused(.chosen, until: nil), .away, .notSetUp(.apps),
  ])
  func noTimeIsPutToALockThatIsNotComing(_ state: LockState) async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 23, 0)
    phone.lock.pretend(state)
    #expect(!phone.drawn.rowLines.joined().contains("11:10 pm"))
    #expect(phone.drawn.lead?.text.contains("apps lock") != true)
    phone.open(.why(.lock))
    #expect(phone.drawn.title?.text.contains("11:10") == false)
    #expect(!phone.drawn.everything.contains("Dusk does this for you"))
  }
}

@Suite struct SoFarAndUnreadTests {
  @Test func theListReadsAsDrawn() async {
    let phone = await Phone(People.losesTrack)
    phone.at(20, 13)
    var now = phone.snapshot
    now.planHistory = [
      PlanEvent(
        at: phone.now, what: .kept(.earlier(lock: TimeOfDay(22, 55))), before: TimeOfDay(23, 10),
        after: TimeOfDay(23, 10), why: .saidKeep),
      PlanEvent(
        at: phone.now, what: .added(.lastCoffee), after: TimeOfDay(14, 50),
        why: .answered(.coffee)),
      PlanEvent(
        at: phone.now, what: .changed(.oneWeekday(weekday: 6, lock: TimeOfDay(0, 10))),
        why: .sleepsLater),
    ]
    let rows = YourPlan.page(.planSoFar, YourPlan.State(), now).rowLines
    #expect(
      rows == [
        "Kept 11:10 pm | January 23. You said keep it",
        "Last coffee by 2:50 pm | January 23. You have a few cups after lunch",
        "Fridays lock at 12:10 am | January 23. You sleep later on Fridays",
      ])
  }

  @Test func aPlanThatCannotBeReadIsNeverSetUpAgain() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    var now = phone.snapshot
    now.planState = .unreadable
    let page = YourPlan.page(.yourPlan, YourPlan.State(), now)
    #expect(page.lead?.text == "Your plan can’t be read right now.")
    #expect(page.texts == ["Your apps still lock at 11:10 pm."])
    #expect(page.main?.label.text == "Try again")
    var state = YourPlan.State()
    #expect(YourPlan.tap(.tap("try-again"), on: .yourPlan, &state, now).count == 1)
    now.planState = .reading
    let reading = YourPlan.page(.yourPlan, YourPlan.State(), now)
    #expect(reading.lead == nil && reading.main == nil)
    #expect(YourPlan.page(.why(.lock), YourPlan.State(), now).main == nil)
  }
}

@Suite struct RenderedFaultTests {
  @Test func aBrokenLockIsNotNamedAsOneThatWillLock() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    phone.lock.pretend(.broken(.accessOff))
    #expect(phone.drawn.rowLines.contains("Night lock | Locking is off"))
    #expect(!phone.drawn.rowLines.joined().contains("apps lock"))
  }

  @Test func underAppsUnlockStandsTheUnlocksReason() async {
    let phone = await Phone(People.losesTrack)
    phone.at(2, 1, 14)
    phone.lock.pretend(.locked(Locked(since: phone.now.addingTimeInterval(-7200))))
    phone.open(.why(.lock))
    #expect(phone.drawn.title?.text == "Apps unlock")
    #expect(phone.drawn.lead?.text == "When you usually wake up")
  }

  @Test func aLineThatIsNotThereDoesNotSayThereIsNoPlan() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    var now = phone.snapshot
    now.plan = now.plan.map { Plan(lines: $0.lines, from: $0.from) }
    let page = YourPlan.page(.why(.tomorrowsTasks), YourPlan.State(), now)
    #expect(page.lead?.text == "Not in your plan")
  }
}

@Suite struct NoDeadEndTests {
  /// By day, a line's page has something to do, or says why there's nothing to.
  @Test func everyReasonPageSaysWhatCanBeDoneOrWhyNot() async {
    let reasons = ["Just the lock, for now", "Left out for now", "Set your own alarm"]
    for person in People.all {
      let phone = await Phone(person)
      phone.at(1, 13)
      var states = [phone.snapshot]
      var without = phone.snapshot
      without.plan = without.plan.map { Plan(lines: [], from: $0.from) }
      states.append(without)
      var refused = without
      refused.allowed[.alarms] = false
      states.append(refused)
      var none = phone.snapshot
      none.plan = nil
      states.append(none)
      for now in states {
        for kind in PlanLineKind.allCases {
          let page = YourPlan.page(.why(kind), YourPlan.State(), now)
          let said = page.lead?.text ?? ""
          #expect(
            page.main != nil || !page.others.isEmpty || reasons.contains { said.hasPrefix($0) },
            "\(person) \(kind.rawValue) \(said)")
        }
      }
    }
  }

  @Test func aLineNobodyListedCanStillBeAdded() async {
    let phone = await Phone(People.losesTrack)
    phone.at(1, 13)
    var now = phone.snapshot
    now.plan = now.plan.map { Plan(lines: $0.lines.filter { $0.kind == .unlock }, from: $0.from) }
    let page = YourPlan.page(.why(.alarm), YourPlan.State(), now)
    #expect(page.main?.label.text == "Add it to my plan")
    now.allowed[.alarms] = false
    let refused = YourPlan.page(.why(.alarm), YourPlan.State(), now)
    #expect(refused.main == nil)
    #expect(refused.lead?.text.hasPrefix("Set your own alarm for ") == true)
  }
}
