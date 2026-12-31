import Foundation
import PlanEngine
import Promises
import StandIns
import Testing

@testable import PlanPages

private func coffeeDrinker() async -> Phone {
  let phone = await Phone(People.losesTrack)
  phone.at(1, 13)
  return phone
}

@Suite struct ChangeTests {
  @Test func takingALineOutIsTwoTapsAndCanBeUndone() async {
    let phone = await coffeeDrinker()
    await phone.tap("lastCoffee")
    await phone.tap("take-out")
    #expect(phone.page == .yourPlan)
    #expect(phone.line(.lastCoffee) == nil)
    #expect(phone.drawn.hasUndo)
    #expect(phone.drawn.rowLines.contains("Last coffee | You took it out"))
    await phone.tap("undo")
    #expect(phone.line(.lastCoffee)?.time == TimeOfDay(14, 50))
    #expect(!phone.drawn.hasUndo)
  }

  @Test func aLineTakenOutComesBackWithOneTap() async {
    let phone = await coffeeDrinker()
    await phone.tap("lastCoffee")
    await phone.tap("take-out")
    phone.at(8, 13)
    #expect(!phone.drawn.hasUndo)
    await phone.tap("add-lastCoffee")
    #expect(phone.line(.lastCoffee) != nil)
    await phone.tap("undo")
    #expect(phone.line(.lastCoffee) == nil)
  }

  /// Reading the plan line by line, each way out closed the plan too. The arrow goes back one page,
  /// and closes a page that's on its own.
  @Test func aLineOpenedFromThePlanLeadsBackToIt() async {
    let phone = await coffeeDrinker()
    await phone.tap("lastCoffee")
    #expect(phone.drawn.wayOut == .back)
    phone.open(.why(.lastCoffee))
    #expect(phone.drawn.wayOut == .back)
  }

  @Test func aLineOpenedFromHomeGoesToThePlanWhenTakenOut() async {
    let phone = await coffeeDrinker()
    phone.open(.why(.lastCoffee))
    let steps = YourPlan.tap(.tap("take-out"), on: phone.page, &phone.state, phone.snapshot)
    #expect(steps == [.send(.plan(.remove(.lastCoffee))), .go(.yourPlan)])
  }

  @Test(arguments: People.all)
  func everyAddOfferedReallyAdds(_ person: Person) async {
    let offered = await Phone(person)
    offered.at(1, 13)
    for row in offered.drawn.rows where row.id.hasPrefix("add-") {
      let phone = await Phone(person)
      phone.at(1, 13)
      await phone.tap(row.id)
      #expect(phone.line(PlanLineKind(rawValue: String(row.id.dropFirst(4)))!) != nil, "\(row.id)")
    }
  }

  @Test(arguments: PlanLineKind.pickedHere)
  func aChangedTimeIsSavedAndCanBeUndone(_ kind: PlanLineKind) async {
    let phone = await Phone(People.losesTrack, keepsUp: KeepsUp.allForTest)
    phone.at(1, 13)
    await phone.tap(kind.rawValue)
    if phone.page != .why(kind) {
      Issue.record("\(kind) has no row")
      return
    }
    let before = phone.line(kind)?.time
    await phone.tap("change")
    #expect(phone.page == .change(kind))
    let new = TimeOfDay(19, 5)
    await phone.put(.time("time", new))
    await phone.tap("save")
    #expect(phone.line(kind)?.time == new)
    #expect(phone.line(kind)?.byHand == true)
    await phone.tap("undo")
    #expect(phone.line(kind)?.time == before)
    #expect(phone.line(kind)?.byHand == false)
  }

  @Test func aTimeThePlanCannotTakeIsSaidSo() async {
    let phone = await coffeeDrinker()
    await phone.tap("dimLights")
    await phone.tap("change")
    await phone.put(.time("time", TimeOfDay(23, 45)))
    // The page is left on the line's own, where the plan's answer shows.
    let steps = YourPlan.tap(.tap("save"), on: phone.page, &phone.state, phone.snapshot)
    for case .send(.plan(let command)) in steps {
      _ = await phone.planner.send(command, at: phone.now)
    }
    phone.page = .why(.dimLights)
    #expect(phone.drawn.texts.contains("Choose a time before the lock."))
    #expect(phone.line(.dimLights)?.time == TimeOfDay(22, 40))
    phone.at(2, 13)
    #expect(!phone.drawn.texts.contains("Choose a time before the lock."))
  }

  /// A line changed by hand stays put for 4 weeks, walked a day at a time.
  @Test(arguments: PlanLineKind.pickedHere)
  func aLineChangedByHandStaysPutForFourWeeks(_ kind: PlanLineKind) async {
    let phone = await Phone(People.losesTrack, keepsUp: KeepsUp.allForTest)
    phone.at(1, 13)
    await phone.tap(kind.rawValue)
    await phone.tap("change")
    await phone.put(.time("time", TimeOfDay(19, 5)))
    await phone.tap("save")
    for day in 1...29 {
      phone.at(day, 13)
      #expect(phone.line(kind)?.time == TimeOfDay(19, 5), "day \(day)")
    }
  }

  /// The lock is changed on its own page. Nothing is suggested about it for 4 weeks.
  @Test func aLockChangedByHandIsLeftAloneForFourWeeks() async {
    let phone = await Phone(People.lateScroller)
    phone.at(1, 13)
    _ = await phone.planner.send(.setLine(.lock, TimeOfDay(23, 0), ends: nil), at: phone.now)
    for day in 1...27 {
      phone.at(day, 13)
      #expect(phone.line(.lock)?.time == TimeOfDay(23, 0), "day \(day)")
      #expect(phone.snapshot.offer == nil, "day \(day)")
    }
  }

  @Test func nothingCanBeChangedOnceAppsAreLocked() async {
    let phone = await coffeeDrinker()
    phone.lock.pretend(.locked(Locked(since: phone.now.addingTimeInterval(-60))))
    for id in YourPlan.pages where id != .planSoFar {
      let page = YourPlan.page(id, YourPlan.State(), phone.snapshot)
      #expect(page.main == nil, "\(id.rawValue)")
      #expect(page.others.isEmpty, "\(id.rawValue)")
    }
    var state = YourPlan.State()
    for tap in ["take-out", "add", "undo"] {
      #expect(YourPlan.tap(.tap(tap), on: .why(.lastCoffee), &state, phone.snapshot) == [])
    }
  }

  /// Someone who said yes, unsure or skip to the health question.
  @Test(arguments: ["yes", "skip", "unsure"], People.all)
  func nothingEarlierIsOfferedToSomeoneCareful(_ answer: String, _ person: Person) async {
    let phone = await Phone(person, health: answer)
    for day in [1, 8, 15, 22] {
      phone.at(day, 13)
      for id in YourPlan.pages {
        let said = YourPlan.page(id, YourPlan.State(), phone.snapshot).everything.joined(
          separator: " ")
        for word in ["Nap", "nap ", "test", "from now on", "Lock at 1"] where id != .planSoFar {
          #expect(!said.contains(word), "\(id.rawValue): \(word)")
        }
      }
      #expect(!phone.drawn.rows.map(\.id).contains("bed"))
    }
  }
}

extension KeepsUp {
  /// Every line a plan can have from these.
  static let allForTest: [KeepsUp] = [.losesTrack, .onlyFreeTime, .cantStopThinking]
}
