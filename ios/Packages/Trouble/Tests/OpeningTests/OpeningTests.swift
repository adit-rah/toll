import Foundation
import Synchronization
import Testing

@testable import Opening

private let now = Date(timeIntervalSince1970: 1_798_140_000)

/// An iPhone that keeps one note, and opens the app again and again.
private final class PretendNote: NoteKeeping {
  let held = Mutex<Data?>(nil)
  let refuses = Mutex(false)
  func read() -> Data? { held.withLock { $0 } }
  func write(_ note: Data) {
    if !refuses.withLock({ $0 }) { held.withLock { $0 = note } }
  }
  var text: String? { read().map { String(decoding: $0, as: UTF8.self) } }
}

@Suite struct OpeningTests {
  private let note = PretendNote()
  private func open(_ build: String = "42") -> OpeningWatch { OpeningWatch(note, build: build) }

  /// A run that iPhone began by itself is nobody's opening.
  @Test func itKnowsWhichVersionWasOpenedLast() {
    let first = open("41")
    #expect(first.before == nil && first.last == nil && !first.isSeen)
    first.seen(at: now)
    #expect(first.last == "41" && first.isSeen)
    first.stayed()
    let behind = open("42")
    #expect(behind.before == "41" && behind.last == "41")
    behind.seen(at: now)
    #expect(behind.before == "41" && behind.last == "42")
    #expect(open("41").before == "42")
  }
  /// It's tapped, and never gets to its first page.
  private func crash(_ build: String = "42") { open(build).seen(at: now) }

  @Test func theFirstOpeningEverIsAnOrdinaryOne() {
    #expect(!open().isBare)
  }

  @Test func theThirdOpeningAfterTwoThatNeverGotThereIsBare() {
    crash()
    #expect(!open().isBare)
    crash()
    let third = open()
    #expect(third.isBare && third.failed == 2 && third.lastFailed == now)
  }

  @Test func oneThatGotThereStartsTheCountAgain() {
    crash()
    let good = open()
    good.seen(at: now)
    good.stayed()
    crash()
    #expect(!open().isBare)
  }

  /// iPhone opened it by itself and ended it again, as often as it likes.
  @Test func iPhonesOwnLaunchesDontCount() {
    for _ in 0..<5 { _ = open() }
    #expect(!open().isBare && note.read() == nil)
    crash()
    for _ in 0..<5 { _ = open() }
    let next = open()
    #expect(next.failed == 1 && !next.isBare)
  }

  /// Launched by iPhone, and brought to the front later.
  @Test func aLaunchCountsFromWhenSomeoneSeesIt() {
    for _ in 0..<2 {
      let launch = open()
      launch.seen(at: now)
      launch.seen(at: now)
    }
    #expect(open().isBare)
  }

  /// Swiped away, or sent to the back before the first page had stayed: it answered, so it was alive.
  @Test func leavingItIsNoCrash() {
    for _ in 0..<5 {
      let launch = open()
      launch.seen(at: now)
      launch.left()
    }
    #expect(!open().isBare)
  }

  @Test func aCrashAfterComingBackCounts() {
    for _ in 0..<2 {
      let launch = open()
      launch.seen(at: now)
      launch.left()
      launch.seen(at: now)
    }
    #expect(open().isBare)
  }

  @Test func onceItStayedNothingLaterInThatRunIsWritten() {
    let launch = open()
    launch.seen(at: now)
    launch.stayed()
    let after = note.read()
    launch.left()
    launch.seen(at: now)
    #expect(note.read() == after && open().failed == 0)
  }

  @Test func theBarePageIsNeitherACrashNorAnOpening() {
    crash()
    crash()
    for _ in 0..<4 {
      let bare = open()
      bare.seen(at: now)
      bare.stayed()
      bare.left()
      #expect(bare.isBare)
    }
    #expect(open().failed == 2)
  }

  @Test func tryAgainIsAnOpeningLikeAnyOther() {
    crash()
    crash()
    let stillBroken = open()
    #expect(stillBroken.tryAgain(at: now))
    #expect(!stillBroken.isBare)
    #expect(open().isBare)

    let mended = open()
    #expect(mended.tryAgain(at: now))
    mended.stayed()
    #expect(!open().isBare && open().failed == 0)
  }

  /// Two taps must not start the app's parts twice.
  @Test func tryAgainAnswersOnce() {
    crash()
    crash()
    let bare = open()
    #expect(bare.tryAgain(at: now) && !bare.tryAgain(at: now))
  }

  @Test func anUpdateGetsAChanceOfItsOwn() {
    crash("42")
    crash("42")
    #expect(!open("43").isBare)
    crash("43")
    #expect(!open("43").isBare)
  }

  @Test(arguments: [
    "", " ", "1", "1 42 9 o", "1 42 -3 o 5", "1 42 99999999999999999999 o 5", "2 42 2 o 5",
    "x 42 2 o 5", "1 42 2 ? 5", "1 42 2 o five", "\u{0}\u{0}\u{0}", "{\"failed\": 2}",
  ])
  func aNoteThatCantBeReadIsNone(_ text: String) {
    note.write(Data(text.utf8))
    #expect(!open().isBare && open().failed == 0)
    crash()
    #expect(open().failed == 1)
  }

  @Test func bytesThatArentTextAreNoNote() {
    note.write(Data([0xff, 0xfe, 0x31, 0x20]))
    #expect(!open().isBare)
  }

  /// Where nothing can be written it can't count, and the app opens as ever.
  @Test func aNoteThatCantBeWrittenChangesNothing() {
    note.refuses.withLock { $0 = true }
    crash()
    crash()
    #expect(!open().isBare)
  }

  /// Always the same size, so on a full disk it takes the place of the one before and no more.
  @Test func theNoteIsSmallAndNeverGrows() throws {
    crash("1.0.38 with spaces and a very long name that nobody should ever give to a build")
    let long = try #require(note.read())
    crash("1")
    crash("1")
    #expect(long.count == OpeningNote.size && note.read()?.count == OpeningNote.size)
    #expect(OpeningNote.size <= 64)
    #expect(note.text?.contains("nobody") == false)
  }
}

@Suite struct InTimeTests {
  /// A disk that never answers.
  private final class Stuck: NoteKeeping {
    let asked = Mutex(0)
    let never = DispatchSemaphore(value: 0)
    func read() -> Data? {
      asked.withLock { $0 += 1 }
      never.wait()
      return nil
    }
    func write(_ note: Data) {
      asked.withLock { $0 += 1 }
      never.wait()
    }
  }

  @Test func aDiskThatNeverAnswersHoldsNothingUp() {
    let disk = Stuck()
    let clock = ContinuousClock()
    let took = clock.measure {
      let launch = OpeningWatch(InTime(disk, limit: 0.05), build: "42")
      #expect(!launch.isBare)
      launch.seen(at: now)
      launch.left()
      launch.seen(at: now)
      launch.stayed()
    }
    // Waited for once, and then it's left alone.
    #expect(took < .seconds(1) && disk.asked.withLock { $0 } == 1)
    disk.never.signal()
  }

  @Test func aDiskThatAnswersIsHeard() {
    let disk = PretendNote()
    for _ in 0..<2 { OpeningWatch(InTime(disk, limit: 5), build: "42").seen(at: now) }
    #expect(OpeningWatch(InTime(disk, limit: 5), build: "42").isBare)
  }
}
