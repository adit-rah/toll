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
  let send: Tapper.Send = { command in
    await log.add(command)
    return .init()
  }
  for tap in [WidgetTap.lockNow, .undo, .lockNow, .lockNow] {
    await tapper.tap(tap, closed: false, uptime: 1, clock: { at(23) }, send: send)
  }
  #expect(await log.all.count == 3)
}

/// Awake at night the widget says what the app's page says, and leaves the sentence out for whoever
/// the page leaves it out for.
@Test(arguments: [WidgetSize.wide, .large])
func awakeAtNightItSaysToGetUpOnlyWhereThePageWould(size: WidgetSize) {
  let person = People.cantStopThinking
  let night = at(3, 12, person).addingTimeInterval(24 * 3600)
  let locked = answer(person, at: night, state: .locked(.init(since: at(23, 10, person))))
  var written = day(person, at: at(12, 0, person))
  func said() -> String? {
    WidgetRule.card(
      at: night, in: person.calendar, WidgetInputs(answer: locked, day: written),
      messages(person, written), size: size
    ).note
  }
  written.mayGetUp = true
  #expect(said() == "Get up for a while. Go back to bed when you\u{2019}re sleepy.")
  written.mayGetUp = false
  #expect(said() == nil)
  written.mayGetUp = nil
  #expect(said() == nil)
}

/// The morning's face says how long they slept, when the app has heard.
@Test func theMorningSaysHowLongTheySlept() {
  let person = People.losesTrack
  let morning = at(7, 5, person).addingTimeInterval(24 * 3600)
  var written = day(person, at: at(12, 0, person))
  written.days = []
  written.slept = .init(night: Night(containing: morning, in: person.calendar), minutes: 433)
  let card = WidgetRule.card(
    at: morning, in: person.calendar,
    WidgetInputs(answer: answer(person, at: morning, state: .open), day: written),
    messages(person, written))
  #expect([card.lead, card.big].compactMap { $0 }.joined(separator: " ") == "You slept 7 h 13 min")
}

private actor Sent {
  var all: [AppCommand] = []
  func add(_ command: AppCommand) { all.append(command) }
}

/// Paused with no day to name, or one too far off for a weekday, or on the day itself: it still says
/// so, and offers to turn on.
@Test(arguments: [nil, 30, 0] as [Int?])
func pausedSaysSoWithoutADayToName(days: Int?) {
  let person = People.losesTrack
  let now = at(12, 0, person)
  let until = days.map { at(23, 0, person).addingTimeInterval(Double($0) * 86_400) }
  let paused = card(person, at: now, state: .paused(.chosen, until: until))
  let said = [paused.lead, paused.big].compactMap { $0 }.joined(separator: " ")
  #expect(said.hasSuffix("is paused."), "\(said)")
  #expect(paused.buttons.map(\.tap) == [.turnOn])
}
