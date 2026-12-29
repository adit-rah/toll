import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// A page is drawn on the main thread, so what it shows never waits for Screen Time. The phone is asked
/// behind it, also when nothing seems to have changed: only the phone knows.
@Suite(.serialized) struct PageAsksNothingTests {
  /// The status, and that Screen Time wasn't asked for it.
  private func shown(_ lock: LockHere, _ phone: CountedPhone, at now: Date) -> LockStatus {
    var status = LockStatus(.open, span: nil, apps: 0, unlocksLeft: nil, version: 0)
    let calls = phone.here {
      status = lock.status(at: now)
      _ = lock.would(.lockNow(from: .app), at: now)
      _ = lock.would(.unlock(.urgent), at: now)
    }
    #expect(calls.toScreenTime == 0, "\(calls)")
    return status
  }

  @Test func afterEveryCommandItKnows() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let evening = day + 7 * 3600
    let all: [(LockCommand?, Bool)] = [
      (nil, false), (.setRules(NightRules(unlocksAWeek: 2)), false), (.lockNow(from: .app), true),
      (nil, true), (.unlock(.fiveMinutes), true), (.unlock(.urgent), false), (nil, false),
      (.lockAgain, true), (.unlockForHelp, false), (.lockAgain, true),
    ]
    for (index, (command, isLocked)) in all.enumerated() {
      let now = evening + Double(index)
      await lock.ask(command, at: now)
      let status = shown(lock, phone, at: now)
      let truth = phone.within { LockRun($0 as FakePhone, in: .current).status(at: now) }
      #expect(status == truth && status.isLocked == isLocked, "\(String(describing: command))")
    }
  }

  enum Found: CaseIterable {
    case before, cold, noAccess, unreadable, noFolder, unreadableSince, missingSince, emptySince
    var isSince: Bool { [.before, .unreadableSince, .missingSince, .emptySince].contains(self) }
  }

  /// Not one shield is read for a status, whatever the app finds: each is a wait for another program.
  /// With no file to read, that's so from the first look on.
  @Test(arguments: Found.allCases, [false, true])
  func aStatusReadsNoShield(found: Found, isLocked: Bool) async throws {
    let (phone, first, day) = try await CallsTests.setUp()
    let now = day + 7 * 3600
    if isLocked { await first.ask(.lockNow(from: .app), at: now) }
    phone.within { phone in
      switch found {
      case .before, .cold: break
      case .noAccess: phone.access = .off
      case .unreadable, .unreadableSince: phone.saved = .unreadable
      case .missingSince: phone.files[LockFiles.book] = nil
      case .emptySince: phone.files = [:]
      case .noFolder: phone.saved = .nowhere
      }
    }
    // An app that was just opened, and has looked at nothing yet when it's cold.
    let lock = found.isSince ? first : phone.here
    if !found.isSince, found != .cold { await lock.ask(nil, at: now + 1) }
    let calls = phone.here { for _ in 0..<13 { _ = lock.status(at: now + 1) } }
    #expect(calls.toScreenTime == 0, "\(calls)")
    #expect(lock.status(at: now + 1).isLocked == phone.within { !$0.shields.isEmpty })
  }

  /// The monitor locks while the app is open.
  @Test func anotherProgramsLockIsShownAtOnce() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let now = day + 7 * 3600
    await phone.here.ask(.lockNow(from: .widget), .tap, at: now)
    #expect(shown(lock, phone, at: now).isLocked)
  }

  /// It was stopped between the file and the shields, so the file is wrong. A page says what the file
  /// does until the phone was asked, which it is right after.
  @Test func whatTheFileHasWrongIsFoundOut() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let now = day + 7 * 3600
    await phone.here.ask(.lockNow(from: .widget), .tap, at: now)
    phone.within { $0.shields = [:] }
    _ = shown(lock, phone, at: now)
    lock.askPhone()
    #expect(shown(lock, phone, at: now).state == .broken(.filesUnusable))
    await lock.ask(nil, at: now + 1)
    #expect(shown(lock, phone, at: now + 1).isLocked)
  }

  /// What was asked before a look ended says nothing about after it.
  @Test func aLookKnowsBetterThanWhatWasAsked() async throws {
    let (_, lock, now) = try await CallsTests.setUp()
    let last = LastBook(WayOutUsed())
    let book = lock.book
    let quiet = try #require(last.quiet)
    last.lookBegins()
    #expect(last.quiet == nil)
    last.lookEnds(.init(book: book, isShut: true, timers: [], opened: last.used.times))
    last.saw(.init(book: book, isShut: false, timers: [], opened: last.used.times), since: quiet)
    #expect(last.isShut(for: book))
    _ = now
  }

  /// One picture of the app asks for the status 13 times. The phone is asked behind the first, and once
  /// more for those that came meanwhile.
  @Test func thePhoneIsAskedOnceForAll() {
    let last = LastBook(WayOutUsed())
    #expect((0..<13).filter { _ in last.isWanted() } == [0])
    #expect(last.isStillWanted())
    #expect((0..<13).filter { _ in last.isWanted() } == [])
    #expect(last.isStillWanted() && !last.isStillWanted())
    #expect(last.isWanted())
  }

  /// "It's urgent" on the page that asks no lock.
  @Test func theBareWayOutIsKnown() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let now = day + 7 * 3600
    await lock.ask(.lockNow(from: .app), at: now)
    #expect(shown(lock, phone, at: now).isLocked)
    _ = BareWayOut(phone, wait: { _ in }, forget: phone.used.again).open(at: now + 5, in: .current)
    #expect(!shown(lock, phone, at: now + 5).isLocked)
    // The next look finds its timer, and what it says is unlocked until then.
    await lock.ask(nil, at: now + 10)
    guard case .unlocked(.urgent, _) = shown(lock, phone, at: now + 10).state else {
      Issue.record("not unlocked")
      return
    }
  }

  /// With a full disk the file goes on saying they're locked.
  @Test func openedWithoutBeingWritten() async throws {
    let (phone, lock, day) = try await CallsTests.setUp()
    let now = day + 7 * 3600
    await lock.ask(.lockNow(from: .app), at: now)
    phone.within { $0.canWrite = false }
    await lock.ask(.unlock(.urgent), at: now + 5)
    #expect(phone.within { $0.shields.isEmpty })
    #expect(!shown(lock, phone, at: now + 5).isLocked)
  }
}
