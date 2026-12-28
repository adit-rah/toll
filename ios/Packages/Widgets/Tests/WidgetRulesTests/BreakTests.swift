import Foundation
import Promises
import StandIns
import Testing
import WidgetRules

/// With nothing to say for hours, the words don't change, and the window still has to: its sky and
/// lamps go by the hour the entry is for.
@Test func thePictureKeepsUpWithTheHourWhenNothingIsSaid() {
  let person = People.losesTrack
  let now = at(13)
  let made = WidgetTimeline.make(
    from: now, in: person.calendar, WidgetInputs(answer: nil, day: nil), messages(person))
  let times = made.entries.map(\.at)
  let gaps = zip(times, times.dropFirst()).map { $1.timeIntervalSince($0) }
  #expect((gaps.max() ?? .infinity) <= 30 * 60)
  #expect(times.count < 100)
}

/// "Lock now" under a friend's "Go to bed" puts the note away only once apps are locked.
@Test func aRefusedLockLeavesTheFriendsNote() async {
  let friend = UUID()
  func sent(_ done: Tapper.Done) async -> [AppCommand] {
    let log = Sent()
    await BedTap.perform(friend) { command in
      await log.add(command)
      return done
    }
    return await log.all
  }
  let lock = AppCommand.lock(.lockNow(from: .friend))
  let away = AppCommand.friends(.doneWithGoToBed(friend))
  let open = LockStatus(.open, span: nil, apps: 3, unlocksLeft: nil, version: 1)
  let locked = LockStatus(
    .locked(.init(since: at(23))), span: nil, apps: 3, unlocksLeft: nil, version: 1)
  #expect(await sent(.init(status: open)) == [lock])
  #expect(await sent(.init()) == [lock])
  #expect(await sent(.init(status: locked)) == [lock, away])
}

/// Locking again after taking it back is a new tap, however soon.
@Test func lockingAgainAfterUndoIsNotTheSameTap() async {
  let tapper = Tapper()
  let log = Sent()
  for tap in [WidgetTap.lockNow, .undo, .lockNow, .lockNow] {
    await tapper.tap(tap, closed: false, uptime: 1, clock: { at(23) }) { command in
      await log.add(command)
      return .init()
    }
  }
  #expect(await log.all.count == 3)
}

private actor Sent {
  var all: [AppCommand] = []
  func add(_ command: AppCommand) { all.append(command) }
}
