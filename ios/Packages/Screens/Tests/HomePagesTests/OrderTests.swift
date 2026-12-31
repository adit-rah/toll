import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import HomePages

/// Which one line or button the land has when several are due, and what gives way.
@Suite struct ExtraTests {
  /// Everything that can be due on one morning, all at once.
  private func everything() -> Snapshot {
    var now = Snapshot.standIn(
      People.losesTrack, at: TimeOfDay(7, 20), night: Night(year: 2026, month: 12, day: 20))
    let at = now.now
    now.facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: at)
    now.facts[.lockRefused] = Fact(.notDone, source: .told, asOf: at)
    now.planState = .unreadable
    now.snagToTell = .lost
    now.facts[.homeQuestion] = Fact(
      Message(
        id: "later", rank: .question, title: Phrase("Move your lock to 11:30 pm?"),
        shows: DateInterval(start: at, duration: 60), opens: PageID("offer")),
      source: .told, asOf: at)
    now.facts[.fullWeek] = Fact(Night(year: 2026, month: 12, day: 28), source: .told, asOf: at)
    now.facts[.fullWeekDays] = Fact(4, source: .told, asOf: at)
    return now
  }

  private func extra(_ now: Snapshot) -> Extra? {
    Screen(now: now, state: .init(), words: TonightWords()).extra()?.which
  }

  /// What's needed now, then what asks, then what only tells. Each waits for the one before it.
  @Test func oneAtATimeInThisOrder() {
    var now = everything()
    let plan = Snapshot.standIn().planState
    #expect(extra(now) == .refusal)
    now.facts[.lockRefused] = nil
    #expect(extra(now) == .unreadablePlan)
    now.planState = plan
    #expect(extra(now) == .snag)
    now.snagToTell = nil
    #expect(extra(now) == .question)
    now.facts[.homeQuestion] = nil
    #expect(extra(now) == .fullWeek)
    now.facts[.fullWeek] = nil
    #expect(extra(now) == nil)
    now.facts[.beenOutside] = Fact(true, source: .told, asOf: now.now)
    #expect(extra(now) == .beenOutside)
  }

  /// At night there's nothing to do about any of them but what the lock said to a tap.
  @Test func atNightOnlyTheLocksAnswerIsSaid() {
    var night = everything()
    let late = at(1, 0, state: .due)
    night.lock = late.lock
    night.now = late.now
    night.would = late.would
    night.facts[.lockRefused] = Fact(.notDone, source: .told, asOf: night.now)
    #expect(extra(night) == .refusal)
    night.facts[.lockRefused] = nil
    #expect(extra(night) == nil)
  }

  @Test func theWarningStandsOverEverythingElse() {
    let page = home(everything())
    #expect(page.parts.dropFirst().first == .warning(Snapshot.drivingWarning))
    #expect(!page.rows.contains { $0.id == "snag" })
  }

  /// What can be done now isn't one of them: it stands beside whichever is due.
  @Test func beingOutsideCanBeSaidWhateverElseIsDue() {
    var now = everything()
    now.planState = Snapshot.standIn().planState
    #expect(home(now).buttons == ["I’m outside"])
    now.facts[.fallsAsleepInDay] = nil
    now.facts[.lockRefused] = nil
    #expect(home(now).buttons == ["I’m outside"])
    now.snagToTell = nil
    let page = home(now)
    #expect(page.buttons == ["I’m outside"] && page.rows.last?.id == "question")
  }

  /// The view never moves for what's under it, so it always fits, whatever is due.
  @Test func theLandNeverHoldsMoreThanItsRoom() {
    for taken in 0...2 {
      for rows in 1...2 {
        for need in [Extra.Need.now, .asks, .tells] {
          for things in 0...6 {
            for held in 0...min(things, 2) {
              let room = Land.room(
                things: things, held: held, taken: taken, extra: (rows, need))
              let used = room.things + taken + (room.extra ? rows : 0)
              // Only what's needed at once, beside things that can be done, goes over it.
              #expect(used <= Land.rows || need == .now && room.things == held)
              #expect(room.things <= 3 && room.things >= min(held, 3))
              switch need {
              case .now: #expect(room.extra)
              case .asks: #expect(room.extra == (held + taken + rows <= Land.rows))
              case .tells: #expect(room.extra == (min(things, 3) + taken + rows <= Land.rows))
              }
            }
          }
        }
      }
    }
    #expect(Land.room(things: 5, taken: 1, extra: nil).things == 3)
    #expect(Land.room(things: 5, taken: 1, extra: (1, .asks)).things == 2)
  }
}
