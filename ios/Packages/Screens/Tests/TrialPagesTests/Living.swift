import Foundation
import Pages
import Promises
import StandIns
import Trials

@testable import TrialPages

/// The person in the pictures, doing a test. Each command goes where the app would send it.
struct Living {
  var now: Snapshot
  var page: PageID
  var state = TenDays.State()
  var closed = false
  var sent: [AppCommand] = []
  private var dice = Dice(seed: 5)
  /// The evening they start.
  static let start = Night(year: 2026, month: 12, day: 29)

  init(_ page: PageID = .tests, _ person: Person = People.losesTrack) {
    self.page = page
    now = .standIn(person, at: TimeOfDay(18, 0), night: Self.start)
    now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
    now.own.trials = Trials()
    know((1...14).reversed().map { SleepStart(night(-$0), TimeOfDay(23, 40)) })
  }

  func night(_ day: Int) -> Night { Self.start.adding(day, in: now.calendar) }

  mutating func know(_ sleeps: [SleepStart]?) {
    now.facts[.recentSleepStarts] = sleeps.map {
      Fact($0, source: .measured(nights: 14), asOf: now.now)
    }
  }

  /// 10:00 am of that day, with every night before it known but these.
  mutating func be(_ day: Int, missing: Set<Int> = []) {
    let person = People.losesTrack
    let fresh = Snapshot.standIn(person, at: TimeOfDay(10, 0), night: night(day - 1))
    (now.now, now.lock, now.tonight) = (fresh.now, fresh.lock, fresh.tonight)
    let times = [TimeOfDay(23, 20), .init(0, 10), .init(23, 50), .init(0, 40), .init(23, 5)]
    know(
      ((day - 14)..<day).filter { !missing.contains($0) }.map {
        SleepStart(night($0), $0 < 1 ? TimeOfDay(23, 40) : times[$0 % 5])
      })
    let around = Around(now)
    now.own.trials?.look(at: around)
  }

  var drawn: Page { TenDays.page(page, state, now) }

  mutating func put(_ input: PageInput) {
    for step in TenDays.tap(input, on: page, &state, now) {
      switch step {
      case .send(let command):
        sent.append(command)
        if case .own(let own) = command,
          let trial = own.read(as: TrialCommand.self, for: TrialCommand.part)
        {
          let around = Around(now)
          now.own.trials?.carryOut(trial, around, using: &dice)
        }
      case .go(let next): page = next
      case .close, .back: closed = true
      default: break
      }
    }
  }

  mutating func tap(_ id: String) { put(.tap(id)) }
  mutating func choose(_ part: String, _ id: String) { put(.choose(part, id)) }

  /// From the invitation to the first day's evening before.
  mutating func start(_ habit: String = "lateCoffee") {
    page = .testInvitation
    tap("choose")
    choose("habit", habit)
    tap("start")
  }
}
