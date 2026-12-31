import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import TheDay
import Words

@testable import DayPages

/// The person in the pictures, on a day with work in it.
private struct Living {
  var now: Snapshot
  var page: PageID
  var state = YourDay.State()
  var closed = false
  var asked: [SystemQuestion] = []
  static let calendars = [
    NamedCalendar(id: "w", name: "Work"), NamedCalendar(id: "h", name: "Home"),
    NamedCalendar(id: "b", name: "Birthdays"),
  ]

  init(
    _ page: PageID, _ hour: Int, _ minute: Int = 0, picked: Picked? = .calendar("w"),
    allowed: Bool? = true
  ) {
    self.page = page
    now = .standIn(People.losesTrack, at: TimeOfDay(hour, minute))
    now.allowed[.calendar] = allowed
    now.allowed[.alarms] = true
    var kept = DayKept()
    if let picked { kept.carryOut(.pick(picked), at: now.now, in: now.calendar) }
    now.own.day = DayNow(kept: kept, calendars: allowed == true ? Self.calendars : [])
    let busy = [event(9, 0, 11, 0), event(11, 30, 14, 0), event(15, 20, 18, 0)]
    now.own.day?.busy = picked == .calendar("w") ? busy : []
  }

  func event(_ hour: Int, _ minute: Int, _ toHour: Int, _ toMinute: Int) -> DateInterval {
    let day = now.calendar.startOfDay(for: now.now)
    func at(_ hour: Int, _ minute: Int) -> Date {
      day.addingTimeInterval(Double(hour * 60 + minute) * 60)
    }
    return DateInterval(start: at(hour, minute), end: at(toHour, toMinute))
  }

  var drawn: Page { YourDay.page(page, state, now) }
  var rows: [Row] {
    drawn.parts.flatMap { if case .rows(let rows) = $0 { rows } else { [] as [Row] } }
  }

  mutating func put(_ input: PageInput) {
    for step in YourDay.tap(input, on: page, &state, now) {
      switch step {
      case .send(.own(let own)):
        guard let command = own.read(as: DayCommand.self, for: DayCommand.part) else { continue }
        let (at, calendar) = (now.now, now.calendar)
        now.own.day?.kept.carryOut(command, at: at, in: calendar)
      case .ask(let question): asked.append(question)
      case .go(let next): page = next
      case .close, .back: closed = true
      default: break
      }
    }
  }
}

@Suite struct DayPageTests {
  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: DayWords.self) == [])
  }

  @Test func aGapAndItsTimer() {
    var life = Living(.freeGap, 14, 40)
    #expect(life.drawn.title?.text == "No events until 3:20\u{a0}pm.")
    #expect(life.drawn.lead?.text == "Take 10\u{a0}minutes away from your phone?")
    life.put(.tap("start"))
    #expect(life.page == .gapTimer)
    #expect(life.drawn.title?.text == "Put your phone down.")
    #expect(life.drawn.lead?.text == "It rings at 2:50\u{a0}pm. Your apps aren’t locked.")
    life.now.allowed[.alarms] = false
    #expect(life.drawn.lead?.text == "Your apps aren’t locked.")
    life.put(.tap("end"))
    #expect(life.closed)
    #expect(life.drawn.title?.text == "Where today went")
  }

  @Test func askingToRingOnlyTheFirstTime() {
    var life = Living(.freeGap, 14, 40)
    life.now.allowed[.alarms] = nil
    life.put(.tap("start"))
    #expect(life.asked == [.alarms])
    #expect(life.page == .gapTimer)
  }

  @Test func theFirstTimeItAsksWhichCalendar() {
    var life = Living(.whereTodayWent, 21, picked: nil, allowed: nil)
    #expect(life.drawn.title?.text == "Which calendar is work?")
    #expect(life.drawn.parts.isEmpty)
    life.put(.tap("ask"))
    #expect(life.asked == [.calendar])
    life.now.allowed[.calendar] = true
    life.now.own.day?.calendars = Living.calendars
    #expect(life.drawn.main?.enabled == false)
    life.put(.choose("calendar", "w"))
    #expect(life.drawn.main?.enabled == true)
    // A second tap takes the tick off.
    life.put(.choose("calendar", "w"))
    #expect(life.drawn.main?.enabled == false)
    life.put(.choose("calendar", "w"))
    life.put(.tap("picked"))
    #expect(life.drawn.title?.text == "Where today went")
    #expect(life.rows.map(\.name.text) == ["Work", "Free time", "Everything else"])
  }

  @Test func whereTheDayWent() {
    let life = Living(.whereTodayWent, 21)
    #expect(life.rows.first?.end == .nothing(Format.length(minutes: 430)))
    #expect(life.rows.first?.mark == .slice(.work))
    #expect(life.drawn.main?.label.text == "Add free time tomorrow")
    let labels = life.drawn.parts.flatMap {
      if case .dayBar(let slices, _, _) = $0 { slices.compactMap(\.label) } else { [] as [Phrase] }
    }
    #expect(labels.map(\.text) == ["Work"])
  }

  @Test func nothingIsSaidAboutWorkThatIsNotKnown() {
    for (picked, allowed) in [(Picked?.some(.none), true), (nil, false), (.calendar("w"), false)] {
      let life = Living(.whereTodayWent, 21, picked: picked, allowed: allowed)
      #expect(life.drawn.title?.text == "Where today went")
      let slices = life.rows.filter { $0.id != "which" }
      #expect(slices.map(\.name.text) == ["Free time", "Everything else"])
      #expect(!"\(life.drawn)".contains("work calendar"))
    }
  }

  @Test func aNoIsNotAskedAgain() {
    var life = Living(.whereTodayWent, 21, picked: nil)
    life.put(.tap("no-calendar"))
    #expect(life.closed)
    #expect(life.drawn.title?.text == "Where today went")
    life = Living(.whereTodayWent, 21, picked: nil, allowed: nil)
    life.put(.answered(.calendar, false))
    #expect(life.now.own.day?.kept.picked == Picked.none)
  }

  /// Everything a tap can reach, with each answer about the calendar.
  @Test func nothingIsWrongOnAnyPage() {
    var moments: [Snapshot] = []
    for (hour, minute) in [(7, 5), (14, 40), (21, 0)] {
      for picked in [nil, Picked.none, .calendar("w")] {
        for allowed in [nil, true, false] {
          moments.append(Living(.freeGap, hour, minute, picked: picked, allowed: allowed).now)
        }
      }
    }
    var timing = Living(.freeGap, 14, 40)
    timing.put(.tap("start"))
    moments.append(timing.now)
    let robot = Robot(YourDay.self, at: moments + Moments.of(People.losesTrack))
    #expect(robot.faults == [])
    #expect(robot.opens == [PageID("free-time")])
  }
}
