import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages

/// One thing asks at a time, and what gives way for it has to come back while it can still be done.
@Suite struct HiddenBehindTests {
  private func outside(_ now: Snapshot) -> Bool { home(now).buttons.contains("I’m outside") }

  /// The warning about driving stands until noon, every morning, and "I’m outside" is over by then.
  @Test func someoneWhoFallsAsleepInTheDayCanStillSayTheyreOutside() {
    let morning = (6 * 60..<12 * 60).map { at($0 / 60, $0 % 60) }
    #expect(morning.contains(where: outside))
    let sleepy = morning.map { minute in
      var now = minute
      now.facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: now.now)
      return now
    }
    #expect(sleepy.contains(where: outside))
  }

  /// Its line is the only way to end free time or add to it.
  @Test func freeTimeThatRunsKeepsItsLineBesideALongQuestion() {
    var now = at(21, 50)
    #expect(home(now).rows.contains { $0.id == "freeTime" })
    now.tasks = [
      TomorrowsTask(
        id: UUID(), text: "Book the dentist", night: now.night.adding(-1, in: now.calendar))
    ]
    #expect(home(now).rows.contains { $0.id == "freeTime" })
    now.facts[.homeQuestion] = Fact(
      Message(
        id: "ask-unlockedOften", rank: .question,
        title: Phrase("Would another time or other apps fit better?"),
        shows: DateInterval(start: now.now, duration: 600), opens: PageID("ask-unlocks")),
      source: .told, asOf: now.now)
    #expect(home(now).rows.contains { $0.id == "freeTime" })
  }
}

/// A line gives a time and no day, so what it names has to come before the next evening does.
@Suite struct TomorrowsLockTests {
  /// Away from home there's no lock tonight, and the lock's next one is tomorrow's.
  @Test func tomorrowsDaytimeLockIsntListedTonight() {
    var now = at(22, 0, state: .away)
    let study = DaytimeLock(
      id: UUID(), name: "Study", weekdays: Set(1...7), from: .init(10, 0), to: .init(12, 0))
    now.daytime = [study]
    let starts = now.now.addingTimeInterval(12 * 3600)
    now.lock.next = NextLock(
      starts: starts, ends: starts + 7200, daytime: study.id, name: study.name)
    let line = home(now).rows.first { $0.name.text.plain == "Study" }
    #expect(line == nil || line?.time?.text.plain.contains("10:00 am") == false)
  }
}
