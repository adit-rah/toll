import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

/// The questions about the app: once, a week after a yes, by day, and never after a bad night.
struct AskAboutTests {
  private let calendar = People.losesTrack.calendar

  /// December 2026. The 6th, 13th and 20th are Sundays.
  private func date(_ day: Int, _ hour: Int) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))
      ?? .distantPast
  }

  /// Nothing else to ask, so that what's on the home screen is this or nothing.
  private func now(_ day: Int, _ hour: Int = 15) -> Snapshot {
    var now = phone(People.losesTrack, at: date(day, hour))
    now.plan = nil
    return now
  }

  private func asker(yes day: Int) async -> Messenger {
    let messenger = messenger()
    await messenger.heard(.answer(message: "ask-invite", .yes), at: date(day, 19))
    return messenger
  }

  private func asks(_ messenger: Messenger, _ now: Snapshot) -> Bool {
    messenger.question(for: now)?.message.opens == PageID("ask-about")
  }
  private func plans(_ messenger: Messenger, _ now: Snapshot) -> [Date] {
    messenger.notifications(for: now).filter { $0.message.message.id == "ask-about" }.map(\.at)
  }

  @Test func aWeekAfterAYes() async {
    let messenger = await asker(yes: 9)
    #expect(!asks(messenger, now(15)))
    #expect(asks(messenger, now(16)))
    #expect(plans(messenger, now(16, 9)) == [date(16, 12)])
  }

  @Test func onlyAfterAYes() async {
    let silent = messenger()
    #expect(!asks(silent, now(16)) && plans(silent, now(16, 9)).isEmpty)
    await silent.heard(.answer(message: "ask-invite", .no), at: date(9, 19))
    #expect(!asks(silent, now(16)) && plans(silent, now(16, 9)).isEmpty)
  }

  /// Someone who said yes on a Sunday would be asked on the day of their first look back.
  @Test func notOnTheFirstSunday() async {
    let messenger = await asker(yes: 6)
    #expect(!asks(messenger, now(13)) && plans(messenger, now(13, 9)).isEmpty)
    #expect(asks(messenger, now(14)))
  }

  /// Their apps lock at 11:10 pm and unlock at 7:00 am. Night is that, whatever the clock says.
  @Test func neverAtNight() async {
    let messenger = await asker(yes: 9)
    var locked = phone(People.losesTrack, at: date(16, 23).addingTimeInterval(11 * 60))
    locked.plan = nil
    #expect(asks(messenger, now(16, 23)) && !asks(messenger, locked))
    #expect(!asks(messenger, now(17, 3)) && asks(messenger, now(17, 8)))
  }

  @Test func neverAfterABadNight() async {
    let messenger = await asker(yes: 9)
    var short = now(16, 9)
    short.facts[.lastNightMinutes] = Fact(250, source: .measured(nights: 1), asOf: short.now)
    var said = now(16, 9)
    said.facts[.calledBad] = Fact(true, source: .told, asOf: said.now)
    for bad in [short, said] {
      #expect(!asks(messenger, bad) && plans(messenger, bad).isEmpty)
    }
    #expect(asks(messenger, now(17)))
  }

  /// Nobody knows today how they'll sleep, so nothing is promised to iPhone for tomorrow.
  @Test func nothingIsPlannedBeforeItsOwnDay() async {
    let messenger = await asker(yes: 9)
    #expect(plans(messenger, now(15, 9)).isEmpty)
  }

  @Test(arguments: [MessageAnswer.yes, .notNow])
  func onceAndForGood(_ answer: MessageAnswer) async {
    let messenger = await asker(yes: 9)
    await messenger.heard(.answer(message: "ask-about", answer), at: date(16, 15))
    for day in 16...30 {
      #expect(!asks(messenger, now(day)) && plans(messenger, now(day, 9)).isEmpty)
    }
  }

  @Test func itIsThatDaysOnlyQuestion() async {
    let messenger = await asker(yes: 9)
    let full = phone(People.losesTrack, at: date(16, 15))
    await messenger.heard(.answer(message: "ask-about", .yes), at: date(16, 15))
    #expect(messenger.question(for: full) == nil)
  }
}
