import Foundation
import Promises
import Testing

@testable import LockRules

/// Someone has the lock before this one, and the new version arrives. Their lock goes on to the end
/// it was given, whichever of the two holds it, and there's never a moment without one.
struct HandOverTests {
  @Test func theAppIsNeverOpened() throws {
    let lived = try Lived.updated(8, 1)
    #expect(lived.phone.saved == .old && lived.isShut)
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut && lived.phone.opened.isEmpty)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut && lived.phone.saved == .book)
    lived.use(to: try lived.date(8, 22, 29))
    #expect(!lived.isShut && !lived.hasOldTimers)
    lived.use(to: try lived.date(8, 22, 30))
    #expect(lived.isShut && lived.phone.shield == .shut && lived.broken() == nil)
    #expect(lived.book.nights.last?.start == .firstUse || lived.book.nights.count <= 1)
  }

  @Test func theAppIsOpenedInTheNight() throws {
    let lived = try Lived.updated(8, 1)
    lived.ask(nil)
    #expect(lived.phone.saved == .book && !lived.phone.oldShut && !lived.hasOldTimers)
    #expect(lived.isShut && lived.phone.opened.isEmpty && lived.broken() == nil)
    let night = Span(lock: try lived.date(7, 22, 30), unlock: try lived.date(8, 7))
    #expect(lived.status.span == night)
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut && lived.phone.opened.isEmpty)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
  }

  /// Until the phone is unlocked once, its files can't be read, but the old hours can.
  @Test func aRestartInTheNight() throws {
    let lived = try Lived.updated(8, 1)
    lived.phone.saved = .unreadable
    lived.phone.spare = LockSpare(until: try lived.date(8, 7))
    lived.use(to: try lived.date(8, 3))
    #expect(lived.isShut && lived.phone.opened.isEmpty)
    lived.phone.saved = .old
    lived.ask(nil, .tap)
    #expect(lived.isShut && lived.phone.opened.isEmpty && lived.phone.saved == .book)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
  }

  @Test func aRestartThatLastsUntilMorning() throws {
    let lived = try Lived.updated(8, 1)
    lived.phone.saved = .unreadable
    lived.phone.spare = LockSpare(until: try lived.date(8, 7))
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 7, 1))
    #expect(!lived.isShut)
    lived.phone.saved = .old
    lived.use(to: try lived.date(8, 22, 30))
    #expect(lived.isShut && lived.phone.saved == .book)
  }

  /// The program is stopped after any step of the hand-over, at any hour, with any number of timers.
  @Test(arguments: [0, 3, 8])
  func stoppedBetweenAnyTwoSteps(days: Int) throws {
    let old = OldPhone(days: days)
    for (day, hour, minute) in [
      (7, 21, 0), (7, 22, 30), (8, 1, 0), (8, 6, 59), (8, 7, 0), (8, 9, 20),
    ] {
      for steps in 0..<120 {
        let lived = try Lived.updated(day, hour, minute, old)
        let wasShut = lived.isShut
        lived.phone.steps = steps
        lived.ask(nil)
        let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
        lived.phone.steps = nil
        let story = "\(days) blocks, \(day). \(hour):\(minute), \(steps) steps"
        let night = try lived.date(7, 22, 30)...(try lived.date(8, 6, 59, second: 59))
        if wasShut, night.contains(lived.now) {
          #expect(lived.phone.opened.isEmpty, "\(story)")
        }
        #expect(lived.phone.timers.count <= 20 && lived.phone.refusedForRoom == 0, "\(story)")
        for _ in 0..<40 {
          lived.use(to: lived.now + 60)
          if night.contains(lived.now), night.contains(lived.now - 120) {
            #expect(lived.isShut, "\(story), at \(lived.now)")
          }
        }
        lived.ask(nil)
        #expect(lived.phone.saved == .book && !lived.hasOldTimers, "\(story)")
        if let wrong = lived.broken() { Issue.record("\(wrong): \(story)") }
        if !wasStopped { break }
      }
    }
  }

  /// iPhone takes none of the new timers for a day. The old lock does its work meanwhile, with every
  /// timer it had.
  @Test(arguments: [0, 8])
  func theOldLockGoesOnUntilTheNextTry(days: Int) throws {
    let lived = try Lived.updated(8, 1, 0, OldPhone(days: days))
    let old = OldPhone(days: days).timers
    lived.phone.refuses = { timer in !old.contains { $0.name == timer.name } }
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
    #expect(lived.phone.timers.keys.sorted() == old.map(\.name).sorted())
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut && lived.phone.opened.isEmpty)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22, 31))
    #expect(lived.isShut && lived.broken() == nil)
    #expect(lived.phone.timers.keys.sorted() == old.map(\.name).sorted())
    lived.phone.refuses = { _ in false }
    lived.use(to: try lived.date(9, 7))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(9, 22, 30))
    #expect(lived.isShut && lived.phone.saved == .book && !lived.hasOldTimers)
  }

  @Test func nothingCanBeSaved() throws {
    let lived = try Lived.updated(8, 1)
    lived.phone.canWrite = false
    lived.ask(nil)
    #expect(lived.send(.skipTonight)?.refusal != nil)
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.isShut && lived.phone.opened.isEmpty && lived.hasOldTimers)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22, 30))
    #expect(lived.isShut)
    lived.phone.canWrite = true
    lived.ask(nil)
    #expect(lived.phone.saved == .book && !lived.hasOldTimers && lived.broken() == nil)
  }

  /// Nothing locked once the free nights were over. Locking is free.
  @Test func afterTheFreeNights() throws {
    let old = OldPhone { file in
      file["trial"] = ["entitled": false, "ended": "2026-12-05T07:00:00Z"]
      file["runtime"] = [String: Any]()
    }
    let lived = try Lived.updated(7, 21, 0, old)
    lived.phone.oldShut = false
    lived.phone.timers = [:]
    lived.ask(nil)
    lived.use(to: try lived.date(7, 22, 30))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// "End the old lock" was pressed. Everything they chose is here, and nothing locks until they say.
  @Test func endedByHand() throws {
    let lived = try Lived.updated(8, 1)
    lived.phone.oldWasEnded = true
    lived.phone.oldShut = false
    lived.phone.timers = [:]
    lived.ask(nil)
    #expect(!lived.isShut && lived.status.state == .paused(.chosen, until: nil))
    lived.use(to: try lived.date(8, 23, 30))
    #expect(!lived.isShut)
    lived.send(.resume)
    let end = try lived.date(9, 7)
    #expect(lived.isShut && lived.status.span?.unlock == end)
  }

  @Test func anUnlockUnderWayLocksAgain() throws {
    let lived = Lived()
    let opened = try lived.date(8, 0, 55)
    let old = OldPhone { file in
      file["door"] = [
        "waitEndsAt": OldPhone.text(opened), "openedAt": OldPhone.text(opened),
        "expiresAt": OldPhone.text(opened + 600), "block": "sleep",
      ]
      file["supplies"] = ["sleep": ["spent": 1, "week": "2026-12-07T05:00:00Z"]]
    }
    try lived.go(8, 1)
    try old.leave(on: lived, setUp: try lived.date(1, 12))
    lived.phone.oldShut = false
    lived.ask(nil)
    #expect(lived.status.state == .unlocked(.fiveMinutes, locksAgain: opened + 600))
    #expect(!lived.isShut && lived.status.unlocksLeft == 3)
    lived.use(to: opened + 600)
    #expect(lived.isShut && lived.broken() == nil)
  }

  @Test func aFlightBeforeTheUpdate() throws {
    let lived = try Lived.updated(8, 1)
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    let end = lived.now + 6 * 3600
    lived.ask(nil)
    #expect(lived.isShut && lived.status.span?.unlock == end && lived.broken() == nil)
    lived.use(to: end - 60)
    #expect(lived.isShut)
    lived.use(to: end)
    #expect(!lived.isShut)
  }
}
