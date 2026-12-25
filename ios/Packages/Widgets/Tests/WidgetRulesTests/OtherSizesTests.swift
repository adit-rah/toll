import Foundation
import Promises
import StandIns
import Testing
import WidgetRules
import Words

private let hours = [(7, 30), (12, 0), (18, 20), (22, 50), (23, 40), (3, 0)]

private func card(_ person: Person, _ state: LockState?, at now: Date, _ size: WidgetSize)
  -> WidgetCard
{
  WidgetRule.card(
    at: now, in: person.calendar, inputs(person, answer(person, at: now, state: state)),
    messages(person), size: size)
}

@Test(arguments: [WidgetSize.small, .lockRectangle, .lockCircle])
func theSmallOnesNeverAskAndHaveNoButton(size: WidgetSize) {
  for person in People.all {
    for (hour, minute) in hours {
      let now = at(hour, minute, person)
      for state in states(now) {
        let small = card(person, state, at: now, size)
        let wide = card(person, state, at: now, .wide)
        #expect(small.buttons.isEmpty)
        #expect(!small.said.hasSuffix("?") || small.said.hasPrefix("Can’t sleep"))
        // A question is the only thing they say differently.
        if !wide.said.contains("?") { #expect(small.said == wide.said) }
      }
    }
  }
}

@Test func theCircleSaysLockedOnlyWhenTheLockDoes() {
  for person in People.all {
    for (hour, minute) in hours {
      let now = at(hour, minute, person)
      for state in states(now) {
        let made = card(person, state, at: now, .lockCircle)
        if case .lockedUntil = made.circle {
          #expect(made.span != nil)
          switch state ?? StandInLock(person).status(at: now).state {
          case .locked, .waiting: break
          default: Issue.record("\(person.id) \(String(describing: state)) says locked")
          }
        }
      }
    }
  }
}

@Test func thePicturesCircleAtTwentyPastSix() {
  let made = card(People.losesTrack, .open, at: at(18, 20), .lockCircle)
  guard case .locksAt(let time, let done) = made.circle else {
    Issue.record("\(String(describing: made.circle))")
    return
  }
  #expect(time == "11:10")
  #expect(done > 0.6 && done < 0.8)
}

@Test func aCircleDrawnAheadNeverShowsALockTimeThatHasPassed() {
  let person = People.losesTrack
  let now = at(20, 0)
  let made = WidgetTimeline.make(
    from: now, in: person.calendar, inputs(person, answer(person, at: now, state: .open)),
    messages(person), size: .lockCircle)
  let lock = at(23, 10)
  for entry in made.entries where entry.at >= lock && entry.at < at(7, 0).addingTimeInterval(86400)
  {
    if case .locksAt = entry.card.circle { Issue.record("\(entry.at) still counts to the lock") }
  }
}

@Test func siriSaysLockedOnlyWhenTheLockDoes() {
  let person = People.losesTrack
  let now = at(22, 0)
  let lock = StandInLock(person)
  let words = WidgetWords(name: AppName("Name"))
  for state in states(now) {
    lock.pretend(state)
    let status = lock.status(at: now)
    let said = OtherWays.reply(
      to: .init(answer: nil, status: status), at: now, in: person.calendar,
      day: day(person, at: now), messages(person), words)
    // Not "unlocked until".
    let claims = said?.contains(" locked until") == true
    #expect(!claims || status.isLocked, "\(String(describing: state)): \(said ?? "")")
  }
  #expect(
    OtherWays.reply(
      to: .init(), at: now, in: person.calendar, day: nil, messages(person), words) == nil)
}

@Test func theOtherWaysSendTheSameLockCommand() {
  for doorway in Doorway.allCases {
    #expect(OtherWays.command(from: doorway) == .lock(.lockNow(from: doorway)))
  }
}

@Test func theWordsPassTheCheck() {
  #expect(WordCheck.findings(in: WidgetWords.self).isEmpty)
}
