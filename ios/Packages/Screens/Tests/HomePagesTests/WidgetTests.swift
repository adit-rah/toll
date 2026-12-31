import Foundation
import Messages
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages

/// Home and the widget, side by side through a whole day. What the widget says is home's big time or a
/// line of its list, at the same time.
@Suite struct WidgetTests {
  enum Morning: String, CaseIterable {
    case nothingKnown, slept, sleptShort, sleepyByDay, sleptEightHours
  }

  static func facts(_ morning: Morning, _ now: inout Snapshot) {
    let minutes: Int? =
      switch morning {
      case .slept, .sleepyByDay: 433
      case .sleptShort: 250
      case .sleptEightHours: 480
      case .nothingKnown: nil
      }
    if let minutes {
      now.facts[.lastNightMinutes] = Fact(minutes, source: .measured(nights: 28), asOf: now.now)
    }
    if morning == .sleepyByDay {
      now.facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: now.now)
    }
  }

  @Test(arguments: People.all, Morning.allCases)
  func sameAsTheWidgetAtEveryMinute(person: Person, morning: Morning) {
    let messages = Messenger(
      appName: "Placeholder", plan: StandInPlan(person), calendar: { person.calendar })
    var wrong: [String] = []
    // What last night adds shows only in the morning, so only the morning is walked again for it.
    let waking = person.awake.minutesAfterNoon + 1380
    let minutes = morning == .nothingKnown ? 0..<1440 : waking..<(waking + 480)
    for minute in minutes.map({ $0 % 1440 }) {
      var now = Snapshot.standIn(person, at: TimeOfDay(minutes: 720 + minute))
      Self.facts(morning, &now)
      guard let widget = messages.message(for: now)?.message else { continue }
      if let fault = Self.disagreement(home(now), widget, now) {
        wrong.append("\(TimeOfDay(minutes: 720 + minute).minutes / 60):\(minute % 60) \(fault)")
      }
    }
    #expect(wrong.prefix(5) == [], "\(person.id) \(morning): \(wrong.count) minutes")
  }

  static func disagreement(_ page: Page, _ widget: Message, _ now: Snapshot) -> String? {
    let title = widget.title.text.plain
    let said = page.said ?? ""
    let differs = "widget “\(title)”, home “\(said)”"
    switch widget.id {
    case "lock-time", "last-hour", "locked", "just-locked", "skipped":
      return said == title ? nil : differs
    case "go-outside": return hasLine("goOutside", title, page) ? nil : "\(differs), no line"
    case "free-time": return hasLine("freeTime", title, page) ? nil : "\(differs), no line"
    case "last-coffee": return hasLine("lastCoffee", title, page) ? nil : "\(differs), no line"
    case "you-slept":
      return "\(said)." == title ? nil : differs
    case "short-night", "sleepy-by-day":
      guard page.texts.contains(title) else { return "no warning, \(differs)" }
      guard let detail = widget.detail?.text.plain else { return nil }
      return "\(said)." == detail ? nil : "widget adds “\(detail)”, home “\(said)”"
    case "dim-lights", "write-tasks":
      guard said.hasPrefix("Apps lock at"), let span = now.lock.span else { return nil }
      return said == "Apps lock at \(now.clock(span.lock).plain)" ? nil : differs
    case "cant-sleep":
      guard let span = now.lock.span else { return differs }
      return said == "Apps locked until \(now.clock(span.unlock).plain)" ? nil : differs
    default:
      return "a line home hasn’t met: \(widget.id) “\(title)”"
    }
  }

  /// The line's own words, or its name and its time in the widget's one sentence.
  private static func hasLine(_ id: String, _ title: String, _ page: Page) -> Bool {
    guard let row = page.rows.first(where: { $0.id == id }) else { return false }
    if row.name.voice.plain == title { return true }
    guard let time = row.time?.text.plain else { return false }
    // Its last 10 minutes, when the widget still gives the time.
    if time == "Now" { return title.hasPrefix("\(row.name.text.plain) by ") }
    return title == "\(row.name.text.plain) by \(time)"
  }

  /// The minutes above are only worth something if the lines they compare were really met.
  @Test func theDayMeetsEveryLineItCompares() {
    var met: Set<String> = []
    for person in People.all {
      let messages = Messenger(
        appName: "Placeholder", plan: StandInPlan(person), calendar: { person.calendar })
      for morning in Morning.allCases {
        for minute in stride(from: 0, to: 1440, by: 10) {
          var now = Snapshot.standIn(person, at: TimeOfDay(minutes: 720 + minute))
          Self.facts(morning, &now)
          if let id = messages.message(for: now)?.message.id { met.insert(id) }
        }
      }
    }
    let wanted: Set = [
      "lock-time", "last-hour", "locked", "go-outside", "free-time", "last-coffee", "you-slept",
      "short-night", "sleepy-by-day", "cant-sleep",
    ]
    #expect(wanted.subtracting(met) == [])
  }

  @Test(arguments: [
    LockState.skipped, .away, .broken(.accessOff), .paused(.chosen, until: nil), .due,
  ])
  func statesTheWidgetAlsoSays(state: LockState) {
    let person = People.losesTrack
    let messages = Messenger(
      appName: "Dusk", plan: StandInPlan(person), calendar: { person.calendar })
    let lock = StandInLock(person)
    lock.pretend(state)
    let now = snapshot(lock, at(18, 20))
    let title = messages.message(for: now)?.message.title.text.plain
    let page = home(now)
    switch state {
    case .skipped: break  // The stand-in's next lock is today's, which only a real skip moves on.
    case .broken: #expect(page.buttons.contains("Turn access back on"))
    case .away: #expect(page.headline?.above == title)
    case .due: #expect(page.said == title)
    // With no day to name, it says only that it's paused.
    case .paused: #expect(title == "Dusk is paused.")
    default: #expect(title == nil)
    }
  }

  @Test func afterSkippingBothGiveTomorrowsTime() async {
    let person = People.losesTrack
    let messages = Messenger(
      appName: "Dusk", plan: StandInPlan(person), calendar: { person.calendar })
    let lock = StandInLock(person)
    _ = await lock.send(.skipTonight, at: moment(18, 20))
    let now = snapshot(lock, at(18, 20))
    #expect(messages.message(for: now)?.message.title.text.plain == home(now).said)
    #expect(home(now).said == "Next lock, tomorrow 11:10 pm")
  }

  @Test func inTheFiveMinutesHomeGivesNoClockTimeToWorkOut() {
    let soon = moment(1, 19)
    let now = at(1, 14, state: .unlocked(.fiveMinutes, locksAgain: soon))
    let page = home(now)
    #expect(page.said == "Your apps are Unlocked")
    #expect(page.parts.contains(.countdown(Phrase("They lock again in"), until: soon)))
  }
}

/// Once apps unlock, "tonight" is the evening ahead, so its lines can be seen all morning.
@Test(arguments: People.all)
func fromTheUnlockToNoonTonightIsTheEveningAhead(person: Person) {
  for minute in stride(from: 7 * 60, to: 12 * 60, by: 1) {
    let now = Snapshot.standIn(person, at: TimeOfDay(minutes: minute))
    guard let span = now.lock.span, span.lock > now.now, let tonight = now.tonight else { continue }
    #expect(tonight.night == Night(containing: span.lock, in: now.calendar))
    #expect(tonight.lines.filter { $0.line.kind == .lastCoffee }.allSatisfy { $0.at > now.now })
  }
}

@Test func lastCoffeeIsThereAllMorning() {
  for minute in 7 * 60..<12 * 60 {
    let page = home(.standIn(People.losesTrack, at: TimeOfDay(minutes: minute)))
    #expect(page.rowLines.contains("2:50 pm Last coffee"), "minute \(minute)")
  }
}

@Test func inTheMorningThisEveningsLockNeedsNoDay() {
  let page = home(.standIn(People.losesTrack, at: TimeOfDay(7, 45)))
  #expect(page.headline?.below == "15 h 25 min left")
}
