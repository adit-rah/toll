import Foundation
import Testing

@testable import TollCore

/// The pause's Live Activity (D159): what it says, when it starts and when it goes. The night is
/// 10:30 pm to 7:00 am; 17 Nov 2026 is a Tuesday.
struct PauseActivityTests {
  let config = TollConfig.defaults
  let asked = date(2026, 11, 17, 23)

  func locked(at now: Date) -> DuskState {
    var state = setUp()
    run(&state, now)
    return state
  }

  /// The night's pause asked at 11 pm: the wait ends 11:01, the apps lock again at 11:11.
  func waiting() -> DuskState {
    var state = locked(at: asked)
    #expect(apply(.startDoor(), &state, asked) == nil)
    run(&state, asked, .doorChosen)
    return state
  }

  /// In the wait, as it starts.
  var expected: PauseActivity {
    PauseActivity(
      id: "sleep-\(Int(date(2026, 11, 17, 23, 1).timeIntervalSince1970))",
      waitStartedAt: asked, opensAt: date(2026, 11, 17, 23, 1),
      endsAt: date(2026, 11, 17, 23, 11), open: false)
  }

  /// Once the app has seen the apps open.
  var opened: PauseActivity {
    var opened = expected
    opened.open = true
    return opened
  }

  func plain(_ text: String) -> String { text.replacingOccurrences(of: "\u{202F}", with: " ") }

  @Test func nothingWithoutAPause() {
    let state = locked(at: asked)
    #expect(PauseActivity.wanted(state, now: asked) == nil)
    #expect(PauseActivity.sync(wanted: nil, running: []) == PauseActivity.Sync())
  }

  /// It starts with the wait, while Dusk is surely in front: the apps' end is known from then.
  @Test func startsWithTheWait() {
    let state = waiting()
    let wanted = PauseActivity.wanted(state, now: asked)
    #expect(wanted == expected)
    #expect(PauseActivity.sync(wanted: wanted, running: []) == .init(start: expected))
  }

  /// In the wait the apps are still locked: both times, the countdown to the first, and never
  /// "Locks again", which would say they're open.
  @Test func inTheWaitItSaysBothTimes() {
    let wanted = PauseActivity.wanted(waiting(), now: asked.addingTimeInterval(30))
    #expect(wanted?.open == false)
    #expect(wanted.map { plain($0.title(in: london)) } == "Apps open 11:01 pm – 11:11 pm")
    #expect(
      wanted.map { plain($0.spoken(in: london)) }
        == "Pause. Apps open from 11:01 pm to 11:11 pm.")
    #expect(wanted.map { !$0.title(in: london).hasPrefix("Locks again") } == true)
  }

  /// The app in front as the wait ends (the sheet's own timer reconciles): the one running is
  /// given "Locks again at" and the countdown to it.
  @Test func afterTheWaitWithDuskInFrontItSaysLocksAgain() {
    var state = waiting()
    run(&state, date(2026, 11, 17, 23, 1), .doorStart)
    #expect(state.door?.phase == .open)
    let wanted = PauseActivity.wanted(state, now: date(2026, 11, 17, 23, 1))
    #expect(wanted == opened)
    #expect(PauseActivity.sync(wanted: wanted, running: [expected]) == .init(update: 0))
    #expect(PauseActivity.sync(wanted: wanted, running: [opened]) == PauseActivity.Sync())
    #expect(plain(opened.title(in: london)) == "Locks again at 11:11 pm")
  }

  /// One countdown in every phase, from the wait's start to the apps locking again: it reaches
  /// 0:00 at the stale date, so it's true whether or not Dusk runs to say they opened.
  @Test func theCountdownIsToTheLockInEveryPhase() {
    for pause in [expected, opened] {
      #expect(pause.countdown == asked...date(2026, 11, 17, 23, 11))
      #expect(pause.countdown.upperBound == pause.staleAt)
      #expect(pause.countdownSpoken == "Ends in")
    }
  }

  /// Dusk closed as the wait ends: nothing can change it, so what it already says must stay true.
  /// "Apps open 11:01 pm – 11:11 pm" is true through the minutes open, and at their end iOS marks
  /// it stale and it says they locked again.
  @Test func afterTheWaitWithDuskClosedItStaysTrue() {
    #expect(expected.staleAt == expected.endsAt)
    #expect(plain(expected.title(in: london)) == "Apps open 11:01 pm – 11:11 pm")
    #expect(plain(expected.endedTitle(in: london)) == "Locked again at 11:11 pm")
  }

  /// Ended: its words once stale, whichever phase it was given.
  @Test func endedSaysLockedAgain() {
    #expect(plain(opened.endedTitle(in: london)) == "Locked again at 11:11 pm")
    #expect(opened.staleAt == date(2026, 11, 17, 23, 11))
  }

  @Test func cancellingTheWaitEndsIt() {
    var state = waiting()
    _ = apply(.cancelDoor, &state, asked.addingTimeInterval(20))
    #expect(PauseActivity.wanted(state, now: asked.addingTimeInterval(20)) == nil)
    #expect(PauseActivity.sync(wanted: nil, running: [expected]) == .init(end: [0]))
  }

  /// "Lock again", in the regret time or after: the pause is over either way.
  @Test func lockingAgainEndsIt() {
    for after in [30.0, 300] {
      var state = waiting()
      let now = date(2026, 11, 17, 23, 1).addingTimeInterval(after)
      run(&state, now, .doorStart)
      _ = apply(.lockDoor, &state, now)
      #expect(PauseActivity.wanted(state, now: now) == nil)
    }
  }

  @Test func itsMinutesEndingEndIt() {
    var state = waiting()
    run(&state, date(2026, 11, 17, 23, 1), .doorStart)
    run(&state, date(2026, 11, 17, 23, 11), .doorEnd)
    #expect(state.door == nil)
    #expect(PauseActivity.wanted(state, now: date(2026, 11, 17, 23, 11)) == nil)
    // Read before the reconcile has run: the times alone say it's over.
    var unreconciled = waiting()
    run(&unreconciled, date(2026, 11, 17, 23, 1), .doorStart)
    #expect(PauseActivity.wanted(unreconciled, now: date(2026, 11, 17, 23, 11)) == nil)
  }

  /// Dusk closed or force-quit while it ran: the next launch ends what's left from before and
  /// keeps the pause still under way, once.
  @Test func aLaunchEndsWhatsLeftFromBefore() {
    let old = PauseActivity(
      id: "sleep-1", waitStartedAt: date(2026, 11, 16, 22, 59),
      opensAt: date(2026, 11, 16, 23), endsAt: date(2026, 11, 16, 23, 10), open: true)
    #expect(PauseActivity.sync(wanted: nil, running: [old]) == .init(end: [0]))
    #expect(
      PauseActivity.sync(wanted: expected, running: [old, expected, expected])
        == .init(end: [0, 2]))
    #expect(
      PauseActivity.sync(wanted: expected, running: [old]) == .init(start: expected, end: [0]))
  }

  @Test func newWordsUpdateTheOneRunning() {
    var shorter = expected
    shorter.endsAt = date(2026, 11, 17, 23, 6)
    #expect(PauseActivity.sync(wanted: shorter, running: [expected]) == .init(update: 0))
  }

  /// Swiped off the Lock Screen, it stays off: a pause is given one once.
  @Test func aPauseGetsOneOnce() {
    #expect(PauseActivity.sync(wanted: expected, running: [], shown: [expected.id]) == .init())
    var next = expected
    next.id = "sleep-2"
    #expect(
      PauseActivity.sync(wanted: next, running: [], shown: [expected.id]) == .init(start: next))
  }

  /// A pause that would outlast its block ends with it, and nothing locks again: no activity.
  @Test func noneWhenTheBlockEndsFirst() {
    let early = date(2026, 11, 18, 6, 55)
    var state = locked(at: early)
    #expect(apply(.startDoor(), &state, early) == nil)
    run(&state, early, .doorChosen)
    #expect(state.door != nil)
    #expect(PauseActivity.wanted(state, now: early) == nil)
  }

  /// A day block's pause has its own times, and no name: anyone holding the phone can read the
  /// Lock Screen.
  @Test func aDayBlocksPauseNamesNoBlock() {
    let now = date(2026, 11, 17, 11)
    var state = setUp(home: false)
    state.places.append(libraryPlace)
    state.blocks.append(studyBlock())
    state.presence[libraryPlace.id] = Presence(isInside: true, at: now)
    run(&state, now)
    #expect(apply(.startDoor(BlockID("study")), &state, now) == nil)
    run(&state, now, .doorChosen)
    let wanted = PauseActivity.wanted(state, now: now)
    #expect(wanted?.subtitle == "Pause")
    #expect(wanted.map { $0.spoken(in: london).contains("Study") } == false)
    #expect(wanted?.endsAt == date(2026, 11, 17, 11, 11))
  }

  @Test func itsWords() {
    #expect(expected.subtitle == "Pause")
    #expect(plain(opened.spoken(in: london)) == "Pause. Locks again at 11:11 pm.")
  }
}
