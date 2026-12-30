import Foundation
import Pages
import Promises
import StandIns
import Testing
import Words

@testable import SettingsPages

@Suite struct ChangeTests {
  static func page(_ id: PageID, _ now: Snapshot) -> Page { Changes.page(id, .init(), now) }

  static func tap(_ input: PageInput, on id: PageID, _ now: Snapshot) -> [PageStep] {
    var state = Changes.State()
    return Changes.tap(input, on: id, &state, now)
  }

  static func pausedUntil(_ steps: [PageStep]) -> Date? {
    for case .send(.lock(.pause(_, let until))) in steps { return until }
    return nil
  }

  // MARK: Pause

  @Test func thePauseIsThePicture() {
    let page = Self.page(.pause, at(20, 30).withAlarm)
    #expect(page.title?.text == "Pause Dusk?")
    #expect(
      page.lead?.text.plain
        == "Your apps won’t lock while Dusk is paused. Your 7:00 am alarm still rings.")
    #expect(page.choices.map(\.name.text) == ["Tonight only", "1 week", "Until I turn it back on"])
    #expect(page.main == nil)
  }

  @Test func anAlarmIsOnlyPromisedWhenIPhoneWillRingIt() {
    #expect(Self.page(.pause, at(20, 30)).lead?.text.contains("alarm") == false)
    var refused = at(20, 30).withAlarm
    refused.allowed[.alarms] = false
    #expect(Self.page(.pause, refused).lead?.text.contains("alarm") == false)
    refused.allowed[.alarms] = nil
    #expect(Self.page(.pause, refused).lead?.text.contains("alarm") == false)
  }

  @Test func eachChoiceIsOneCommand() {
    let now = at(20, 30)
    #expect(
      Self.tap(.choose("pause", "tonight"), on: .pause, now)
        == [.send(.lock(.skipTonight)), .go(.tonight)])
    #expect(
      Self.tap(.choose("pause", "open"), on: .pause, now)
        == [.send(.lock(.pause(.chosen, until: nil))), .go(.pausedOpen)])
    #expect(Self.tap(.tap("on"), on: .pause, now) == [.send(.lock(.resume)), .go(.tonight)])
  }

  /// Seven nights, and it ends when the last of them does.
  @Test(arguments: People.all) func aWeekIsSevenNightsForEveryone(person: Person) throws {
    let calendar = person.calendar
    for time in stride(from: 0, to: 1440, by: 45) {
      let now = at(time / 60, time % 60, person)
      let until = try #require(
        Self.pausedUntil(Self.tap(.choose("pause", "week"), on: .pause, now)))
      let usual = try #require(now.usual)
      let spans = (-1...9).compactMap { day -> Span? in
        let night = now.night.adding(day, in: calendar)
        return usual.byWeekday[night.weekday(in: calendar)].flatMap {
          night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
        }
      }
      // It never ends while they'd be asleep, and the lock that's on isn't one of the seven.
      #expect(!spans.contains { $0.contains(until) }, "\(person.id) \(time)")
      let on = now.lock.isNight ? now.lock.span : nil
      let skipped = spans.filter { $0.unlock > now.now && $0.unlock <= until && $0 != on }
      #expect(skipped.count == 7, "\(person.id) \(time)")
    }
  }

  @Test func aPauseNeverOpensALockThatsOn() {
    let page = Self.page(.pause, locked())
    #expect(page.choices.map(\.id) == ["week", "open"])
    #expect(
      page.lead?.text.plain == "Your apps stay locked until 7:00 am. The pause starts then.")
    // It stays here, and the same page then says it's waiting.
    let steps = Self.tap(.choose("pause", "open"), on: .pause, locked())
    #expect(steps == [.send(.lock(.pause(.chosen, until: nil)))])
  }

  /// The night has begun, and no app is locked: the lock time has just passed, or they've 5 minutes.
  @Test func nobodyIsToldThatAppsStayLockedWhileTheyreOpen() {
    var now = locked()
    let span = now.lock.span
    now.lock = LockStatus(.due, span: span, apps: 6, unlocksLeft: 3, version: 1)
    #expect(Self.page(.pause, now).lead?.text == "Your apps won’t lock while Dusk is paused.")
    now.lock = LockStatus(
      .unlocked(.fiveMinutes, locksAgain: now.now + 200), span: span, apps: 6, unlocksLeft: 2,
      version: 1)
    #expect(Self.page(.pause, now).lead?.text.plain == "The pause starts at 7:00 am.")
  }

  @Test func theStandInLockKeepsThePauseForTheMorning() async {
    let lock = StandInLock(People.losesTrack)
    let night = moment(1, 0)
    _ = await lock.send(.pause(.chosen, until: nil), at: night)
    var now = at(1, 0)
    now.lock = lock.status(at: night)
    #expect(now.lock.isLocked)
    let waiting = Self.page(.pause, now)
    #expect(waiting.title?.text == "The pause starts when apps unlock.")
    #expect(waiting.lead?.text == "It lasts until you turn it back on.")
    #expect(waiting.buttons == ["Don’t pause"])
    #expect(Self.tap(.tap("dont-pause"), on: .pause, now) == [.send(.lock(.resume)), .back])
  }

  @Test func whilePausedOneTapTurnsItBackOn() {
    let page = Self.page(
      .pause, at(20, 30, state: .paused(.chosen, until: moment(20, 30) + 86_400)))
    #expect(page.title?.text == "Dusk is paused.")
    #expect(page.lead?.text == "Your apps won’t lock until tomorrow.")
    #expect(page.buttons == ["Turn Dusk back on"])
  }

  @Test func withNoEndThePictureIsShownOnce() {
    let page = Self.page(.pausedOpen, at(20, 30, state: .paused(.chosen, until: nil)))
    guard case .bigTime(let above, let value, let below, _, _) = page.parts.first else {
      Issue.record("no headline")
      return
    }
    #expect(
      [above.text, value.text, below?.text] == [
        "Dusk is off until", "you turn it on", "Your apps won’t lock.",
      ])
    #expect(page.texts == ["What didn’t work?"])
    #expect(page.choices.map(\.name.text) == ["The time", "The apps", "It didn’t help"])
    #expect(page.buttons == ["Turn Dusk back on"])
    #expect(Self.tap(.choose("why", "time"), on: .pausedOpen, at(20, 30)) == [.go(.lockTimes)])
    #expect(Self.tap(.choose("why", "apps"), on: .pausedOpen, at(20, 30)) == [.go(.lockedApps)])
  }

  // MARK: Something's changed

  @Test func theListIsThePicture() {
    let page = Self.page(.whatsChanged, at(20, 30))
    #expect(page.title?.text == "What changed?")
    #expect(page.lead?.text == "Choose one to see what Dusk will do.")
    let all = [
      "I have a new baby", "I’m ill", "I’m away", "I’m going through a hard time",
      "I work shifts", "Something big is coming up", "It’s Ramadan",
    ]
    #expect(page.choices.map(\.name.text) == all)
    // At night the same ones, as a list, and each opens the same page.
    let night = locked()
    let rows = Self.page(.whatsChanged, night).rows
    #expect(rows.map(\.name.text) == all)
    #expect(rows.map(\.id) == page.choices.map(\.id))
    for id in rows.map(\.id) {
      let steps = Self.tap(.tap(id), on: .whatsChanged, night)
      #expect(steps.count == 1)
      #expect(steps == Self.tap(.choose("changed", id), on: .whatsChanged, at(20, 30)))
    }
  }

  /// What's on opens the page that ends it, never the one that turns it on again.
  @Test(arguments: [
    ("baby", Situation.newBaby, "new-baby-on"), ("hard-time", .hardTime, "hard-time-on"),
    ("shifts", .shifts, "shifts-on"), ("ramadan", .ramadan, "ramadan-on"),
    ("big", .somethingBig, "something-big-plan"),
  ])
  func whatIsOnOpensItsWayBack(id: String, situation: Situation, page: String) {
    for var now in [at(20, 30), locked()] {
      now.situation.insert(situation)
      #expect(Self.tap(.tap(id), on: .whatsChanged, now) == [.go(PageID(page))])
      #expect(Self.tap(.choose("changed", id), on: .whatsChanged, now) == [.go(PageID(page))])
    }
  }

  @Test func illIsThePictureAndBothAnswersKeepTheirWord() {
    let now = at(20, 30).withAlarm
    let page = Self.page(.ill, now)
    #expect(page.title?.text == "Should your apps still lock?")
    #expect(
      page.lead?.text.plain
        == "Suggestions and tests stop until you’re better. Your 7:00 am alarm still rings.")
    #expect(page.buttons == ["Keep locking them", "Pause until I’m better"])
    #expect(
      Self.tap(.tap("keep-locking"), on: .ill, now)
        == [.send(.plan(.set(.ill, true))), .go(.tonight)])
    #expect(
      Self.tap(.tap("until-better"), on: .ill, now)
        == [
          .send(.plan(.set(.ill, true))), .send(.lock(.pause(.ill, until: nil))), .go(.pausedOpen),
        ])
    // Someone who had paused says they should lock again.
    let paused = at(20, 30, state: .paused(.chosen, until: nil))
    #expect(Self.tap(.tap("keep-locking"), on: .ill, paused).contains(.send(.lock(.resume))))
  }

  @Test func gettingBetterIsOneTap() {
    var now = at(20, 30, state: .paused(.ill, until: nil))
    now.situation.insert(.ill)
    now.planHistory = [PlanEvent(at: moment(18, 0), what: .situation(.ill, true))]
    let page = Self.page(.ill, now)
    #expect(page.title?.text.plain == "You’re ill, since December 23.")
    #expect(
      page.lead?.text == "Suggestions and tests stop until you’re better. Your apps won’t lock.")
    #expect(
      Self.tap(.tap("normal"), on: .ill, now)
        == [.send(.plan(.set(.ill, false))), .send(.lock(.resume)), .go(.tonight)])
    #expect(Self.page(.whatsChanged, now).choices[1].detail?.text.plain == "Since December 23")
    // A pause they chose for another reason isn't ended by getting better.
    now.lock = at(20, 30, state: .paused(.chosen, until: nil)).lock
    #expect(!Self.tap(.tap("normal"), on: .ill, now).contains(.send(.lock(.resume))))
  }

  @Test func awayIsThePicture() {
    let page = Self.page(.away, at(20, 30))
    #expect(page.title?.text == "When are you back?")
    #expect(page.lead?.text == "Suggestions and tests stop until then. Your apps still lock.")
    #expect(
      page.choices.map(\.name.text.plain) == [
        "Sunday, January 3", "Choose another day", "I don’t know yet",
      ])
  }

  @Test func theDayTheyreBackEndsItByItself() {
    let steps = Self.tap(.choose("back", "day"), on: .away, at(20, 30))
    #expect(steps.first == .send(.plan(.set(.away, true))))
    let back = Night(year: 2027, month: 1, day: 3)
    #expect(steps.asked == [.back(back)])

    var own = OwnState()
    for case .send(.own(let command)) in steps {
      let kept = own.keepSettings(command)
      #expect(kept)
    }
    #expect(own[.back] == back)
    var now = at(20, 30)
    now.situation.insert(.away)
    now.own = own
    #expect(Return.due(now).isEmpty)
    now.now = back.date(at: TimeOfDay(11, 59), in: now.calendar)! - 86_400
    #expect(Return.due(now).isEmpty)
    now.now = back.date(at: TimeOfDay(12), in: now.calendar)!
    #expect(Return.due(now).first == .plan(.set(.away, false)))
    #expect(
      Self.page(.away, now).lead?.text.plain
        == "Suggestions and tests start again on Sunday, January 3. Your apps still lock.")
    #expect(Self.tap(.tap("normal"), on: .away, now).asked == [.back(nil)])
    now.situation.remove(.away)
    #expect(Return.due(now).isEmpty)
  }

  @Test func anotherDayIsTheOneOnTheWheel() {
    let now = at(20, 30)
    var state = Changes.State()
    guard case .dayPicker(_, _, let value, let from) = Changes.page(.awayDay, state, now).parts[0]
    else {
      Issue.record("no wheel")
      return
    }
    #expect(value == from && from > now.now)
    // iPhone's wheel gives midnight, which is the start of that day and not the night before it.
    let midnight = now.calendar.startOfDay(for: from + 3 * 86_400)
    #expect(Changes.tap(.day("day", midnight), on: .awayDay, &state, now) == [])
    #expect(
      Changes.tap(.tap("save"), on: .awayDay, &state, now).asked
        == [.back(Night(year: 2026, month: 12, day: 27))])
  }
}
