import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct MovementTests {
  let list = page(.list)
  let above = page(.above)
  let awake = page(.whole, light: .awakeAtNight)

  /// "Lock now" turns the page too, and the page's own step took the lock's movement away.
  @Test func theLocksMovementWinsOverThePagesThatTurnWithIt() {
    let (evening, night) = (moment(21), moment(23, state: nightState))
    let locks = MoveCause(from: evening, to: night, tab: .settings)
    #expect(locks.isTheLock && Movement.between(list, list, locks) == .set)
    let wakes = MoveCause(from: night, to: evening, tab: .settings)
    #expect(wakes.isTheLock && Movement.between(list, list, wakes) == .rise)
    let nothing = MoveCause(from: evening, to: evening, tab: .settings)
    #expect(!nothing.isTheLock && Movement.between(list, list, nothing) == .push)
  }

  /// One title was seen through the other for a quarter of a second.
  @Test func theWordsOfTwoPagesAreNeverSeenOverEachOther() {
    for movement in Movement.allCases where movement != .iPhonesOwn {
      for still in [true, false] where still || movement != .push {
        let motion = movement.motion(MoveSettings(reduceMotion: still))
        #expect(motion.wordsLeave > 0 && motion.wordsLeave < motion.seconds, "\(movement)")
      }
    }
    #expect(Movement.push.motion(MoveSettings()).wordsLeave == 0)
  }

  @Test func oneOrderedRulePicks() {
    let everything = MoveCause(
      iPhoneDraws: true, lockHappened: true, firstLookThisMorning: true, fromOutside: true,
      tab: .settings)
    #expect(Movement.between(awake, list, everything) == .iPhonesOwn)
    var cause = everything
    cause.iPhoneDraws = false
    #expect(Movement.between(awake, list, cause) == .set)
    cause.lockHappened = false
    #expect(Movement.between(awake, list, cause) == .rise)
    cause.firstLookThisMorning = false
    #expect(Movement.between(awake, list, cause) == .open)
    cause.fromOutside = false
    #expect(Movement.between(awake, list, cause) == .dim)
    #expect(Movement.between(list, awake, cause) == .dim)
    #expect(Movement.between(list, list, cause) == .push)
    #expect(Movement.between(list, above, cause) == .tilt)
    #expect(Movement.between(above, above, cause) == .step)
  }

  @Test(arguments: [Page.Tab.sleep, .friends, .settings])
  func listsSlideInTheThreeListTabs(tab: Page.Tab) {
    #expect(Movement.between(list, list, MoveCause(tab: tab)) == .push)
  }

  @Test func listsElsewhereStep() {
    #expect(Movement.between(list, list, MoveCause(tab: .tonight)) == .step)
    #expect(Movement.between(list, list, MoveCause()) == .step)
  }

  @Test func theLengths() {
    let lengths: [Movement: Double] = [
      .tilt: 0.22, .step: 0.2, .set: 0.9, .rise: 1.2, .dim: 0.25, .open: 0.3,
    ]
    for (movement, seconds) in lengths {
      #expect(movement.motion(MoveSettings()).seconds == seconds)
    }
  }

  @Test(arguments: Movement.allCases)
  func reduceMotionMakesEveryMovementAFade(movement: Movement) {
    let motion = movement.motion(MoveSettings(reduceMotion: true))
    if movement == .iPhonesOwn {
      #expect(motion.shape == .system)
    } else {
      #expect(motion == Motion(shape: .fade, seconds: 0.3))
    }
  }

  @Test(arguments: [MoveSettings(afterLock: true), MoveSettings(lowPower: true)])
  func nothingSlidesAfterTheLockOrInLowPower(settings: MoveSettings) {
    for movement in [Movement.push, .tilt, .open, .rise] {
      #expect(movement.motion(settings).shape == .fade)
    }
    #expect(Movement.set.motion(settings).shape == .set)
    #expect(Movement.dim.motion(settings).shape == .dim)
    #expect(Movement.step.motion(settings).shape == .step)
  }
}

struct StartsOverTests {
  private func page(_ id: String, _ title: String) -> Page {
    Page(PageID(id), .above, title: Phrase(title))
  }

  @Test func aPageThatIsNowAnotherOpensAtItsTop() {
    #expect(Movement.startsOver(page("nap", "Take a nap"), page("nap", "Alarm set")))
  }

  @Test func aNumberInItsNameLeavesItWhereItIs() {
    #expect(
      !Movement.startsOver(page("open", "Open for 5 minutes"), page("open", "Open for 4 minutes")))
  }

  @Test func thePageItWasStaysWhereItIs() {
    #expect(!Movement.startsOver(page("nap", "Take a nap"), page("nap", "Take a nap")))
  }

  @Test func aNewNameIsANewPageAlready() {
    #expect(!Movement.startsOver(page("nap", "Take a nap"), page("home", "Tonight")))
  }
}
