import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import Proof

private func moment(_ state: LockState, apps: [DaytimeOn] = [], noTimer: Bool = false) -> Snapshot {
  var now = Snapshot.standIn(at: .init(18, 20))
  now.lock = LockStatus(
    state, span: now.lock.span, apps: 6, unlocksLeft: nil, version: 1, daytime: apps,
    hasNoTimerToLock: noTimer)
  return now
}

private func wrong(_ parts: [Part], _ state: LockState) -> Bool {
  let page = Page(PageID("made-up.lock"), .list, wayOut: .close, parts: parts)
  return !lockClaims(page, moment(state)).isEmpty
}

private func words(_ text: String, large: String? = nil) -> [Part] {
  [.words(Phrase(text, large: large))]
}

private let soon = Date.distantFuture
private let nothingLocks: [LockState] = [
  .notSetUp(.access), .notSetUp(.apps), .notSetUp(.times), .broken(.accessOff),
  .broken(.appsGone), .broken(.timersRefused), .broken(.filesUnusable), .skipped, .away,
  .paused(.chosen, until: nil), .paused(.ill, until: soon),
]
private let open: [LockState] =
  nothingLocks + [
    .open, .due, .overdue(since: .distantPast), .unlocked(.fiveMinutes, locksAgain: soon),
  ]
private let shut: [LockState] = [.locked(Locked(since: .distantPast)), .waiting(opens: soon)]

struct LockRuleTests {
  private func bigTime(_ above: String, _ value: Phrase, locked: Bool = false) -> Part {
    .bigTime(above: Phrase(above), value: value, below: nil, locked: locked, opens: nil)
  }

  @Test(arguments: [
    "6 apps lock from 11:10 pm.", "Apps lock at 11:10 pm.", "Locking in 20 minutes",
    "Apps lock tonight.", "Put it down. Apps lock at midnight.",
  ])
  func noLockTimeIsGivenWhenNothingWillLock(said: String) {
    // After a skip the next lock is real, and within a day its time alone says which.
    for state in nothingLocks where state != .skipped || said.contains("tonight") {
      #expect(wrong(words(said), state), "\(state)")
    }
    #expect(!wrong(words(said), .open))
  }

  @Test func aRowABigTimeAndAButtonAreReadWhole() {
    let time = Phrase("11:10 pm")
    let paused = LockState.paused(.chosen, until: nil)
    #expect(wrong([.rows([Row("r", time: time, Phrase("Reminder before the lock"))])], paused))
    #expect(wrong([bigTime("Apps lock", time)], paused))
    #expect(wrong([.button(PageButton("b", Phrase("Lock at 11:10 pm")))], paused))
    let bar = TimeBar(
      from: .distantPast, to: soon, piece: .init(start: .distantPast, duration: 1),
      label: Phrase("Free"), lock: .distantPast, marks: [])
    #expect(wrong([.timeBar(bar)], paused))
  }

  @Test func aLockNowButtonMaySayHowLongForWhileATapWouldDoIt() {
    let said = "Lock now until 7:00 am"
    let button: [Part] = [.button(PageButton("b", Phrase(said)))]
    for state in [LockState.skipped, .paused(.chosen, until: nil), .paused(.ill, until: soon)] {
      #expect(!wrong(button, state), "\(state)")
    }
    #expect(wrong(button, .broken(.appsGone)))
    #expect(wrong(words(said), .paused(.chosen, until: nil)))
  }

  @Test func aTimeBeingPickedIsNoClaimAndOneOnlyShownIs() {
    func picker(steps: Bool) -> Part {
      .steppers([
        Stepper(
          "lock", Phrase("Lock"), Phrase("11:40 pm"), less: Phrase("Earlier"),
          more: Phrase("Later"), steps: steps)
      ])
    }
    let paused = LockState.paused(.chosen, until: nil)
    #expect(!wrong([picker(steps: true)], paused))
    #expect(wrong([picker(steps: false)], paused))
  }

  @Test(arguments: [
    "Your apps won’t lock tonight.", "Nothing will lock.", "Choose when apps lock.",
    "Your usual lock time is 11:10 pm.", "Apps would lock from 11:10 pm to 7:00 am.",
    "Lock apps now", "No lock until Friday at 11:10 pm.", "A lock can be 14 hours at most.",
  ])
  func sayingThatNothingWillIsFine(said: String) {
    #expect(!wrong(words(said), .paused(.chosen, until: nil)))
  }

  @Test func aLockMoreThanADayOffNeedsItsDayAfterASkip() {
    var now = moment(.skipped)
    let page = Page(
      PageID("made-up.lock"), .list, wayOut: .close, parts: words("Apps lock at 11:10 pm."))
    #expect(lockClaims(page, now).isEmpty)
    now.lock = LockStatus(
      .skipped, span: Span(lock: now.now + 100_000, unlock: now.now + 130_000), apps: 6,
      unlocksLeft: nil, version: 1)
    #expect(!lockClaims(page, now).isEmpty)
    #expect(!wrong(words("Next lock, Friday at 11:10 pm"), .skipped))
    #expect(wrong(words("Next lock, Friday at 11:10 pm"), .broken(.appsGone)))
  }

  @Test func aDateIsADayOnlyWhenItsTheOneTheLockComesBack() {
    var now = moment(.open)
    let back = now.calendar.date(from: DateComponents(year: 2027, month: 12, day: 30, hour: 12))
    now.lock = LockStatus(
      .paused(.chosen, until: back), span: nil, apps: 6, unlocksLeft: nil, version: 1)
    func faults(_ said: String) -> [String] {
      lockClaims(Page(PageID("made-up.lock"), .list, wayOut: .close, parts: words(said)), now)
    }
    #expect(faults("Apps lock at 11:00 pm again from December 30.").isEmpty)
    #expect(!faults("Apps lock at 11:00 pm again from December 29.").isEmpty)
    #expect(!faults("Apps lock at 11:00 pm again from January 30.").isEmpty)
    // Nothing comes back, so no date makes it true.
    #expect(wrong(words("Apps lock at 11:00 pm from December 30."), .broken(.accessOff)))
  }

  @Test(arguments: ["Apps locked until 7:00 am.", "Your apps are still locked."])
  func nothingSaysLockedWhileAppsAreOpen(said: String) {
    for state in open { #expect(wrong(words(said), state), "\(state)") }
    for state in shut { #expect(!wrong(words(said), state), "\(state)") }
  }

  @Test(arguments: ["Your apps are unlocked.", "Not locked yet.", "Nothing will lock."])
  func nothingSaysOpenWhileAppsAreShut(said: String) {
    for state in shut { #expect(wrong(words(said), state), "\(state)") }
    #expect(!wrong(words(said), .open))
  }

  @Test func aDrawnLockIsAClaimToo() {
    let drawn = bigTime("Night", Phrase("On"), locked: true)
    #expect(wrong([drawn], .open))
    #expect(!wrong([drawn], shut[0]))
    let row = Part.rows([Row("night", Phrase("Night"), locked: true)])
    #expect(wrong([row], .open))
    #expect(!wrong([row], shut[0]))
    let coming = Row("lock", time: Phrase("11:10 pm"), Phrase("6 apps lock"), locked: true)
    #expect(!wrong([.rows([coming])], .open))
  }

  @Test func aPageWrongOnlyAtLargeTextOrAloudIsCaught() {
    let large = words("Good evening.", large: "Apps locked until 7.")
    #expect(wrong(large, .open))
    let aloud = [Part.words(Phrase("Good evening.", spoken: "Your apps are locked."))]
    #expect(wrong(aloud, .open))
  }

  @Test func noTimerMeansNoPromiseToLockAgain() {
    let now = moment(.unlocked(.urgent, locksAgain: soon), noTimer: true)
    let page = Page(
      PageID("made-up.lock"), .list, wayOut: .close, parts: words("They lock again in 15 minutes."))
    #expect(!lockClaims(page, now).isEmpty)
  }

  @Test func theWalkSeesEveryState() {
    let seen = Set(Moments.all.map { "\($0.lock.state)".prefix { $0 != "(" } })
    #expect(seen.count == 11, "\(seen)")
  }

  private func claims(_ text: String, on page: String, _ state: LockState) -> [String] {
    let made = Page(
      PageID(page), .list, wayOut: .back,
      parts: [bigTime("6 apps lock", Phrase(text), locked: true)])
    return lockClaims(made, moment(state))
  }

  private let notOn: [LockState] = [
    .notSetUp(.access), .notSetUp(.apps), .notSetUp(.times), .paused(.chosen, until: nil),
  ]

  @Test func setupMayNameTimesWhileThereIsNoLock() {
    for state in notOn {
      #expect(claims("11:10 pm to 7:00 am", on: "setup-plan", state) == [])
      #expect(!claims("Apps are locked", on: "setup-plan", state).isEmpty)
    }
  }

  @Test func setupIsJudgedInFullOnceTheLockIsOn() {
    for state in [LockState.open, .away, .broken(.accessOff), .paused(.ill, until: nil)] {
      #expect(!claims("11:10 pm to 7:00 am", on: "setup-plan", state).isEmpty)
    }
  }

  @Test func noOtherPageMayNameTimesBeforeTheLockIsSetUp() {
    for state in notOn {
      #expect(!claims("11:10 pm to 7:00 am", on: "made-up.lock", state).isEmpty)
    }
  }

  @Test func aSkipMayBeTakenBackByNameAndOnlyASkip() {
    let offer = "Lock at 11:10 pm after all"
    #expect(!wrong(words(offer), .skipped))
    #expect(wrong(words(offer), .away))
    #expect(wrong(words(offer), .paused(.chosen, until: nil)))
    #expect(wrong(words("Apps lock tonight at 11:10 pm"), .skipped))
  }
}
