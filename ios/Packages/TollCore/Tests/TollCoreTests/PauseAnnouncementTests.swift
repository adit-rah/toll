import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// What VoiceOver is told as a pause moves on (D139): its wait starting, and the apps opening,
/// named by the block. Nothing for any other change.
struct PauseAnnouncementTests {
  let night = date(2026, 11, 17, 23)

  func blocked() -> DuskState {
    var s = setUp()
    run(&s, night)
    return s
  }

  @Test func theWaitStartingIsSaid() {
    var s = blocked()
    #expect(PauseAnnouncement.text(from: nil, state: s) == nil)
    #expect(apply(.startDoor(), &s, night) == nil)
    #expect(
      PauseAnnouncement.text(from: nil, state: s) == "Wait started. Opens in 1 minute.")
    // The same phase again, as on any redraw, says nothing.
    #expect(PauseAnnouncement.text(from: .waiting, state: s) == nil)
  }

  @Test func theAppsOpeningAreSaidWithTheTimeTheyLockAgain() {
    var s = blocked()
    #expect(apply(.startDoor(), &s, night) == nil)
    run(&s, night.addingTimeInterval(60), .doorStart)
    let until = Copy.time(date(2026, 11, 17, 23, 11))
    #expect(
      PauseAnnouncement.text(from: .waiting, state: s)
        == "Paused. Locked apps are open until \(until).")
    // Back in the app after the wait ended in the background: still said once.
    #expect(PauseAnnouncement.text(from: nil, state: s) != nil)
    #expect(PauseAnnouncement.text(from: .open, state: s) == nil)
  }

  /// A day block's pause is said by its name and its own wait (D136).
  @Test func aDayBlocksPauseIsSaidByItsName() {
    var s = setUp()
    var late = Block(
      id: BlockID("late"), name: "Late", kind: .other, place: nil,
      schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: Data([3]))
    late.pauses = Block.Pauses(weekly: 3, waitSeconds: 120, minutes: 15)
    s.blocks.append(late)
    run(&s, night)
    #expect(apply(.startDoor(late.id), &s, night) == nil)
    #expect(
      PauseAnnouncement.text(from: nil, state: s) == "Wait started. Opens in 2 minutes.")
    run(&s, night.addingTimeInterval(120), .doorStart)
    let until = Copy.time(date(2026, 11, 17, 23, 17))
    #expect(
      PauseAnnouncement.text(from: .waiting, state: s)
        == "Late paused. Apps locked during Late are open until \(until).")
  }

  /// Cancelling, Lock again and the pause's end are said by the screen that follows, not here.
  @Test func nothingIsSaidOnceThePauseIsGone() {
    var s = blocked()
    #expect(apply(.startDoor(), &s, night) == nil)
    #expect(apply(.cancelDoor, &s, night.addingTimeInterval(10)) == nil)
    #expect(s.door == nil)
    #expect(PauseAnnouncement.text(from: .waiting, state: s) == nil)
  }
}
