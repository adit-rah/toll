import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

private let person = People.typedTimes
private let calendar = person.calendar
private let first = Night(year: 2026, month: 3, day: 2)

private func day(_ later: Int) -> Night { first.adding(later, in: calendar) }

private func started() -> History {
  var history = History()
  history.started = first
  return history
}

/// Someone with everything already known, at 9:30 in the morning.
private func quiet(_ later: Int, state: LockState? = nil, situation: Situation = []) -> Snapshot {
  var snapshot = phone(
    person, at: day(later).date(at: .init(9, 30), in: calendar) ?? .distantPast, state: state,
    situation: situation)
  snapshot.allowed[.calendar] = false
  snapshot.allowed[.health] = false
  snapshot.lastFreeTime = nil
  // They've said they can't get outside, so that question is done with.
  snapshot.plan = Plan(
    lines: snapshot.plan?.lines.filter { $0.kind != .goOutside } ?? [], from: .sleep(nights: 28))
  return snapshot
}

private func asked(_ snapshot: Snapshot, _ history: History = started()) -> Message? {
  messenger(history, calendar: calendar).question(for: snapshot)?.message
}

private func own(_ name: String, _ later: Int = 20) -> Snapshot {
  var snapshot = quiet(later)
  snapshot.own[OwnKey<Bool>(name)] = true
  return snapshot
}

struct ConnectTests {
  @Test func everyoneIsAskedAboutSigns() {
    let said = asked(own("signsNotAsked"))
    #expect(said?.id == "ask-healthSigns")
    #expect(said?.title.text == "Do any of these happen to you?")
    #expect(said?.opens == PageID("health-signs"))
    #expect(asked(quiet(20))?.id != "ask-healthSigns")
    var ill = own("signsNotAsked")
    ill.situation = .ill
    #expect(asked(ill) == nil)
  }

  @Test func unlockingOftenAsksAboutTheTime() {
    // A Tuesday: near the weekly review it's asked there instead.
    var snapshot = quiet(20)
    snapshot.now += 2 * 86_400
    #expect(snapshot.night.weekday(in: snapshot.calendar) == 3)
    snapshot.facts[.planAsks] = Fact([.unlockedOften], source: .told, asOf: snapshot.now)
    let said = asked(snapshot)
    #expect(said?.id == "ask-unlockedOften")
    #expect(said?.title.text == "Would another time fit better?")
    #expect(said?.opens == PageID("lock-times"))
  }

  /// From Friday to Sunday the weekly review is due within two days, and asks it there.
  @Test func nearTheWeeklyReviewItIsNotAskedOnHome() {
    var snapshot = quiet(20)
    snapshot.facts[.planAsks] = Fact([.unlockedOften], source: .told, asOf: snapshot.now)
    var asks: [Bool] = []
    for _ in 0..<7 {
      let weekday = snapshot.night.weekday(in: snapshot.calendar)
      asks.append((asked(snapshot)?.id == "ask-unlockedOften") != [6, 7, 1].contains(weekday))
      snapshot.now += 86_400
    }
    #expect(asks == Array(repeating: true, count: 7))
  }

  @Test func earlyStartsAskWhichDays() {
    let said = asked(own("startsEarlyOften"))
    #expect(said?.title.text == "Which days do you start early?")
    #expect(said?.opens == PageID("start-early"))
  }

  @Test func notificationsAreAskedForTheMorningAfterALockWorked() {
    var snapshot = quiet(20)
    #expect(asked(snapshot)?.id != "ask-notifications")
    snapshot.allowed[.notifications] = nil
    let said = asked(snapshot)
    #expect(said?.title.text == "Should Appname tell you if it can’t lock?")
    #expect(said?.opens == PageID("can-use"))
    snapshot.nights = []
    #expect(asked(snapshot) == nil)
  }

  @Test func twoWeeksPausedOffersJustTheLock() {
    let paused = LockState.paused(.chosen, until: nil)
    var snapshot = quiet(40, state: paused)
    snapshot.nights = [
      NightRecord(night: day(25), planned: nil, start: .onTime, end: .onTime, version: 1)
    ]
    let said = asked(snapshot)
    #expect(said?.title.text == "Just the lock")
    #expect(said?.opens == PageID("just-the-lock"))
    snapshot.nights = [
      NightRecord(night: day(30), planned: nil, start: .onTime, end: .onTime, version: 1)
    ]
    #expect(asked(snapshot)?.id != "ask-justTheLock")
  }

  /// Everything that can be asked is true every day, and nothing is ever answered.
  @Test func sixtyDaysWithEverythingToAskDoNotNag() {
    let messages = messenger(started(), calendar: calendar)
    var shown: [(day: Int, id: String)] = []
    for later in 0..<60 {
      var snapshot = phone(
        person, at: day(later).date(at: .init(9, 30), in: calendar) ?? .distantPast)
      snapshot.facts[.lastNightMinutes] = Fact(240, source: .told, asOf: snapshot.now)
      snapshot.facts[.planAsks] = Fact([.unlockedOften], source: .told, asOf: snapshot.now)
      snapshot.own[OwnKey<Bool>("signsNotAsked")] = true
      snapshot.own[OwnKey<Bool>("startsEarlyOften")] = true
      snapshot.allowed[.notifications] = nil
      guard let id = messages.question(for: snapshot)?.message.id else { continue }
      messages.shown(id, at: snapshot.now)
      shown.append((later, id))
    }
    let counted = shown.filter { $0.id != "review-line" }
    for one in counted where one.day >= 14 {
      #expect(counted.filter { $0.day > one.day - 7 && $0.day <= one.day }.count <= 3)
    }
    let new = shown.filter { AskingOrder.all.contains($0.id) }
    for (one, next) in zip(new, new.dropFirst()) { #expect(next.day - one.day >= 7) }
    for id in AskingOrder.all {
      #expect(new.filter { $0.id == id }.count <= 3, "\(id) keeps coming back")
    }
  }
}
