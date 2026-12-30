import Foundation
import Messages
import Pages
import Promises
import StageRules
import Testing
import WidgetRules

@testable import Start

@MainActor @Suite(.serialized) struct OfferAgainBreakerTests {
  /// On the second Sunday, with an earlier lock on offer. The Sleep tab has been open since Saturday.
  private func secondSunday(open tab: Page.Tab) async -> OfferLife {
    let life = OfferLife { day, _ in (23.5 * 60 + Double(day % 5) * 3, 30 * 60) }
    await life.setUp()
    #expect(await life.live(until: "earlier"))
    let someone = life.someone
    someone.open(PageID("sunday"))
    await someone.act(.choose("lock", "right"))
    await life.answer(true)
    for _ in 0..<6 { await life.nextDay() }
    someone.show(tab)
    #expect(life.offer == nil)
    await life.nextDay()
    return life
  }

  private func review(_ life: OfferLife, by row: String) async {
    let someone = life.someone
    await someone.tap(row)
    for _ in 0..<8 where someone.pageID != PageID("sunday-next") {
      if let next = someone.page?.main?.id {
        await someone.tap(next)
      } else if let one = someone.controls.last(where: {
        if case .choose = $0 { true } else { false }
      }) {
        await someone.act(one)
      } else {
        break
      }
    }
  }

  @Test func sundaysYesIsTakenFromTheSleepTab() async {
    let life = await secondSunday(open: .sleep)
    let someone = life.someone
    let before = life.times(someone.status.span)
    for turn in 1...3 {
      await review(life, by: "reviews")
      await someone.act(.choose("change", "yes"))
      await someone.host.settled()
      if life.offer == nil { break }
    }
    #expect(life.times(someone.status.span) != before)
  }

  /// Someone who can't get outside is never told to go, on Home or on the widget.
  @Test func theCurtainsOnEveryKindOfMorning() async {
    for what in ["usual", "skipped", "paused", "off", "noApps"] {
      let life = await OfferLife.evening([])
      let someone = life.someone
      _ = await someone.host.carryOut(
        .send(.plan(.told(question: PlanQuestion.outside.rawValue, answers: ["no"]))))
      switch what {
      case "skipped": _ = await someone.host.carryOut(.send(.lock(.skipTonight)))
      case "paused":
        _ = await someone.host.carryOut(
          .send(.lock(.pause(.chosen, until: someone.now.addingTimeInterval(3 * 86400)))))
      case "off": _ = await someone.host.carryOut(.send(.lock(.pause(.chosen, until: nil))))
      default: break
      }
      if what == "noApps" { someone.iPhone.set { $0.allows = false } }
      for (hour, minute) in [(6, 50), (7, 40), (8, 5), (8, 15)] {
        someone.wait(till: hour, minute)
        await someone.front()
        let home = life.home.joined(separator: "|")
        #expect(!home.contains("Go outside"), "\(what) \(someone.clock)")
        #expect(!widget(someone).contains("Go outside"), "widget, \(what) \(someone.clock)")
        if home.contains("Your apps are unlocked.") {
          #expect(!someone.iPhone.isShut, "\(what) \(someone.clock)")
        }
      }
    }
  }

  private func widget(_ someone: Someone) -> String {
    let folder = someone.iPhone.folder
    func read<Value: Decodable>(_ path: String) -> Value? {
      let path = (path as NSString).lastPathComponent
      let data =
        someone.iPhone.state.withLock { $0.files[path] }
        ?? (try? Data(contentsOf: folder.appending(path: path)))
      return data.flatMap { LeftFile.value(Value.self, in: $0) }
    }
    let day: WidgetDay? = read(WidgetDay.file)
    let answer: WidgetAnswer? = read(WidgetAnswer.file)
    let calendar = someone.iPhone.calendar
    let messages = Messenger(
      appName: "App", plan: DayPlan(day, calendar: calendar), history: History(),
      calendar: { calendar })
    return WidgetRule.card(
      at: someone.now, in: calendar, WidgetInputs(answer: answer, day: day), messages
    ).voice
  }

  /// "Lock earlier tomorrow" is kept away for one evening, wherever the phone is.
  @Test(arguments: [true, false]) func answeredTonightIsOverTheNextDay(_ yes: Bool) async {
    let life = await OfferLife.evening([31.5])
    let someone = life.someone
    func answered() -> Bool {
      let now = someone.host.snapshot()
      return now.facts.value(FactKey<Bool>("plan.answeredTonight"), at: now.now) == true
    }
    #expect(!answered())
    await life.answer(yes)
    #expect(answered())
    for zone in ["America/Vancouver", "Pacific/Honolulu", "America/St_Johns", "America/Toronto"] {
      someone.iPhone.set { $0.zone = zone }
      await someone.launch()
      #expect(answered(), "\(zone) \(someone.clock)")
      #expect(!life.home.joined(separator: "|").contains("earlier tomorrow"), "\(zone)")
    }
    await life.nextDay()
    #expect(!answered())
    // Another early start is asked about, on its own evening.
    await life.calendarChanges(to: [31.5])
    #expect(life.offer != nil)
  }

  private func mornings() async -> OfferLife {
    let life = OfferLife { day, weekday in
      (23.5 * 60 + Double(day % 5) * 3, (day >= 0 && weekday >= 6 ? 33.25 : 31.5) * 60)
    }
    await life.setUp()
    _ = await life.someone.host.carryOut(.send(.plan(.add(.alarm))))
    // An alarm of their own, before apps unlock.
    _ = await life.someone.host.carryOut(
      .send(.plan(.setLine(.alarm, TimeOfDay(6, 45), ends: nil))))
    #expect(await life.live(until: "steadyMornings"))
    return life
  }

  @Test(arguments: ["same", "hour"]) func nothingIsSetUnderTheLock(_ choice: String) async {
    let life = await mornings()
    let someone = life.someone
    someone.open(PageID("alarm-time"))
    guard let ends = life.offer?.ends else { return }
    someone.wait(until: ends.addingTimeInterval(5))
    #expect(someone.host.snapshot().lock.isNight)
    await someone.act(.choose("wake", choice))
    await someone.host.settled()
    #expect(someone.host.snapshot().plan?.line(.alarm)?.time == TimeOfDay(6, 45))
  }

  /// The page was drawn with the plan's offer. The offer ends before the page is drawn again.
  @Test(arguments: ["same", "hour"]) func theAlarmIsTheTimeOnTheScreen(_ choice: String) async {
    let life = await mornings()
    let someone = life.someone
    someone.open(PageID("alarm-time"))
    let read = life.words
    guard let ends = life.offer?.ends else { return }
    // The offer ends at 6 on a Sunday, under the lock, where nothing is taken. By 11 a tap is.
    someone.wait(until: ends.addingTimeInterval(5 * 3600))
    #expect(!someone.host.snapshot().lock.isNight)
    await someone.act(.choose("wake", choice))
    await someone.host.settled()
    let alarm = someone.host.snapshot().plan?.line(.alarm)?.time
    if let alarm { #expect(read.contains(OfferLife.written(alarm)), "\(read)") }
  }
}
