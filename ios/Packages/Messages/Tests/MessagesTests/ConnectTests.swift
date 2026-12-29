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
    #expect(said?.title.text == "Would another time or other apps fit better?")
    #expect(said?.opens == PageID("ask-unlocks"))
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
    #expect(asked(snapshot)?.id != "ask-notifications")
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

  @Test func moreOrSteadierIsAskedOnce() {
    let messages = messenger(started(), calendar: calendar)
    let said = messages.question(for: quiet(20))?.message
    #expect(said?.title.text == "More sleep, or steadier sleep?")
    #expect(said?.opens == PageID("ask-wantsMore"))
    messages.shown("ask-wantsMore", at: quiet(20).now)
    for later in 21..<120 {
      #expect(messages.question(for: quiet(later))?.message.id != "ask-wantsMore")
    }
    var told = quiet(20)
    told.facts[.wantsMoreSleep] = Fact(false, source: .told, asOf: told.now)
    #expect(asked(told)?.id != "ask-wantsMore")
    // It leads to earlier nights, so only after a clear "no" to the health question.
    for health in [HealthAnswer.careful, .notAsked] {
      let other = messenger(started(), calendar: calendar, health: health)
      #expect(other.question(for: quiet(20))?.message.id != "ask-wantsMore")
    }
  }

  @Test func sevenDaysIllAsksOnceWhetherItsStillTrue() {
    func ill(_ later: Int) -> Snapshot {
      var snapshot = quiet(later, situation: .ill)
      let since = day(10).date(at: .init(9), in: calendar) ?? .distantPast
      snapshot.planHistory = [PlanEvent(at: since, what: .situation(.ill, true))]
      return snapshot
    }
    let messages = messenger(started(), calendar: calendar)
    #expect(messages.question(for: ill(16))?.message.id != "ask-stillIll")
    let said = messages.question(for: ill(17))?.message
    #expect(said?.title.text == "Is this still true?")
    #expect(said?.opens == PageID("still-ill"))
    messages.shown("ask-stillIll", at: ill(17).now)
    #expect(messages.question(for: ill(18)) == nil)
  }

  @Test func aCardInTheMorningDoesNotHoldBackAQuestion() {
    let messages = messenger(started(), calendar: calendar)
    messages.shown("coffee-card", at: quiet(20).now)
    #expect(messages.question(for: own("startsEarlyOften"))?.message.id == "ask-start-early")
  }

  /// Before they've left home, which is as long as the coffee card stays.
  private func early(_ later: Int, situation: Situation = []) -> Snapshot {
    var snapshot = quiet(later, situation: situation)
    snapshot.now = day(later).date(at: .init(7, 0), in: calendar) ?? .distantPast
    // A question due today would take its place.
    snapshot.facts[.wantsMoreSleep] = Fact(true, source: .told, asOf: snapshot.now)
    return snapshot
  }

  @Test func theCoffeeCardIsOnHomeForOneDay() async {
    let messages = messenger(started(), calendar: calendar)
    #expect(messages.card(for: early(20))?.message.id == "coffee-card")
    messages.shown("coffee-card", at: early(20).now)
    #expect(messages.card(for: early(20))?.message.id == "coffee-card")
    #expect(messages.card(for: early(27))?.message.id != "coffee-card")
  }

  @Test func okPutsTheCoffeeCardAway() async {
    let messages = messenger(started(), calendar: calendar)
    messages.shown("coffee-card", at: early(20).now)
    await messages.answered("coffee-card", .yes, at: early(20).now)
    #expect(messages.card(for: early(20))?.message.id != "coffee-card")
  }

  @Test(arguments: [Situation.ill, .newBaby, .hardTime, .justTheLock])
  func nobodyPromisedQuietGetsTheCoffeeCard(_ situation: Situation) {
    let messages = messenger(started(), calendar: calendar)
    #expect(messages.card(for: early(20, situation: situation))?.message.id != "coffee-card")
  }

  enum Answering: CaseIterable { case everything, nothing, noToAll }

  /// Everything that can be asked is true until it's answered.
  @Test(arguments: Answering.allCases) func sixtyDaysDoNotNag(_ how: Answering) async {
    let messages = messenger(started(), calendar: calendar)
    var shown: [(day: Int, id: String)] = []
    var done: Set<String> = []
    for later in 0..<60 {
      var snapshot = phone(
        person, at: day(later).date(at: .init(9, 30), in: calendar) ?? .distantPast)
      snapshot.facts[.lastNightMinutes] = Fact(240, source: .told, asOf: snapshot.now)
      if !done.contains("ask-unlockedOften") {
        snapshot.facts[.planAsks] = Fact([.unlockedOften], source: .told, asOf: snapshot.now)
      }
      if done.contains("ask-wantsMore") {
        snapshot.facts[.wantsMoreSleep] = Fact(true, source: .told, asOf: snapshot.now)
      }
      snapshot.own[OwnKey<Bool>("signsNotAsked")] = !done.contains("ask-healthSigns")
      snapshot.own[OwnKey<Bool>("startsEarlyOften")] = !done.contains("ask-start-early")
      snapshot.allowed[.notifications] = done.contains("ask-notifications") ? true : nil
      guard let id = messages.question(for: snapshot)?.message.id else { continue }
      messages.shown(id, at: snapshot.now)
      shown.append((later, id))
      switch how {
      case .everything:
        done.insert(id)
        await messages.answered(id, .yes, at: snapshot.now)
      case .noToAll: await messages.answered(id, .no, at: snapshot.now)
      case .nothing: break
      }
    }
    print("WALK \(how): " + shown.map { "\($0.day) \($0.id)" }.joined(separator: "; "))
    let counted = shown.filter { $0.id != "review-line" }
    for one in counted where one.day >= 14 {
      #expect(counted.filter { $0.day > one.day - 7 && $0.day <= one.day }.count <= 3)
    }
    let new = shown.filter { AskingOrder.all.contains($0.id) }
    for (one, next) in zip(new, new.dropFirst()) { #expect(next.day - one.day >= 7) }
    for id in AskingOrder.all {
      let times = new.filter { $0.id == id }.count
      #expect(times <= (how == .nothing ? 3 : how == .noToAll ? 2 : 1), "\(id): \(times)")
    }
  }
}
