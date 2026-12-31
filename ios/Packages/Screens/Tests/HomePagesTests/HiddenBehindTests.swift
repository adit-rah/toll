import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages
@testable import PlanPages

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

/// On the morning of the week's review the button is one tap away, on the page of its own line.
@Suite struct ReviewMorningTests {
  private func morning(_ hour: Int, _ minute: Int, review: Bool = true) -> Snapshot {
    var now = at(hour, minute)
    now.facts[.homeQuestion] =
      review
      ? Fact(
        Message(
          id: "review-line", rank: .question, title: Phrase("Your weekly review is ready"),
          shows: DateInterval(start: now.now, duration: 3600), opens: PageID("sunday")),
        source: .told, asOf: now.now) : nil
    return now
  }

  private func canSaySo(_ now: Snapshot) -> Bool {
    let page = YourPlan.page(.why(.goOutside), .init(), now)
    return page.main?.id == "outside" && page.main?.label.text == "I’m outside"
  }

  @Test func theListIsWholeAndHasNoButton() {
    let page = home(morning(7, 8))
    #expect(page.rows.map(\.id) == ["goOutside", "lastCoffee", "freeTime", "question"])
    #expect(page.buttons.isEmpty)
  }

  /// At every minute it can be said it's on Tonight, or on the page that a line in sight opens.
  @Test func itsAlwaysOnTonightOrOneTapAway() {
    var state = Home.State()
    var minutes = 0
    for minute in 5 * 60..<13 * 60 {
      let plain = morning(minute / 60, minute % 60, review: false)
      let now = morning(minute / 60, minute % 60)
      let counts = home(plain).buttons.contains("I’m outside")
      #expect(canSaySo(now) == counts, "\(minute / 60):\(minute % 60)")
      guard counts else { continue }
      minutes += 1
      let opens = Home.tap(.tap("goOutside"), on: .tonight, &state, now)
      #expect(home(now).rows.contains { $0.id == "goOutside" } && opens == [.go(.why(.goOutside))])
    }
    #expect(minutes > 30)
  }

  @Test func whatNeedsTheButtonOnTonightKeepsIt() {
    var sleepy = morning(7, 8)
    sleepy.facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: sleepy.now)
    #expect(home(sleepy).buttons == ["I’m outside"])
    var snag = morning(7, 8)
    snag.snagToTell = .lost
    #expect(home(snag).buttons == ["I’m outside"])
  }

  /// Opening it is the answer, and one that was gone through from the Sleep tab isn't waiting either.
  @Test func onceTheReviewIsOpenedTheButtonIsBack() {
    var now = morning(7, 8)
    var state = Home.State()
    #expect(
      Home.tap(.tap("question"), on: .tonight, &state, now)
        == [.send(.answer(message: "review-line", .yes)), .go(PageID("sunday"))])
    now.facts[.lastReview] = Fact(now.eveningAhead, source: .told, asOf: now.now)
    #expect(
      home(now).buttons == ["I’m outside"] && !home(now).rows.contains { $0.id == "question" })
    now.facts[.lastReview] = Fact(
      now.eveningAhead.adding(-7, in: now.calendar), source: .told, asOf: now.now)
    #expect(home(now).buttons.isEmpty && home(now).rows.last?.id == "question")
  }
}
