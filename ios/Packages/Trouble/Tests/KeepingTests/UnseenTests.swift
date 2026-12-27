import Foundation
import SavedFiles
import Testing

@testable import Keeping

private struct Said: Codable, Sendable, Equatable {
  var coffee: Int?
  var asked = false
  var lines: [String] = []
  var byDay: [String: Int] = [:]
}

/// Someone writes a file that nobody could open yet: iPhone started the app while the phone was locked.
@Suite struct UnseenTests {
  private let disk = TestDisk()
  private let clock = TestClock()
  private let before = Said(coffee: 1, asked: true, lines: ["a"], byDay: ["mon": 1])

  private func opened() -> (Waiting, AnswersFile<Said>?) {
    let clock = clock
    let waiting = Waiting(clock: { clock.now })
    let files = KeptFiles(disk: disk) { waiting }
    return (waiting, AnswersFile(.setup, kept: breakerFolder, files: files))
  }
  private var onDisk: Said? {
    AnswersFile<Said>(.setup, kept: breakerFolder, disk: disk)?.read().value
  }

  /// Written before the phone was locked, by an app that's gone since.
  private func startLocked() throws -> (Waiting, AnswersFile<Said>) {
    #expect(try #require(opened().1).keep(before))
    disk.set { $0.isLocked = true }
    let (waiting, file) = opened()
    return (waiting, try #require(file))
  }

  /// A keeper that takes what it said for all there is, and goes on doing so. It asked first, or not.
  @Test(arguments: [true, false]) func whoeverNeverLooksAgainLosesNothing(_ asks: Bool) throws {
    let (waiting, file) = try startLocked()
    if asks { #expect(file.read() == .unread) }
    var mine = Said(lines: ["b"], byDay: ["tue": 2])
    #expect(!file.keep(mine))
    // It isn't what's in the file, so nobody is told so.
    #expect(file.read() == .unread && file.isUnseen)

    disk.set { $0.isLocked = false }
    waiting.tryAgain()
    #expect(
      onDisk
        == Said(coffee: 1, asked: true, lines: ["a", "b"], byDay: ["mon": 1, "tue": 2]))
    #expect(!disk.has("waiting-setup.json") && waiting.unsaved().isEmpty)

    // Still built on its own, and it takes one of its own away.
    mine.coffee = 3
    mine.lines = ["c"]
    #expect(file.keep(mine))
    let all = Said(coffee: 3, asked: true, lines: ["a", "c"], byDay: ["mon": 1, "tue": 2])
    #expect(onDisk == all && file.read() == .kept(all))
    // Now it has looked, so what it takes away is gone.
    #expect(file.keep(Said()) && onDisk == Said())
  }

  @Test func whatWasSaidIsThereAtTheNextOpening() throws {
    let (_, file) = try startLocked()
    file.keep(Said(coffee: 2))
    // The next one finds a copy that it can't open either, and leaves it there.
    let (waiting, later) = opened()
    later?.keep(Said(lines: ["b"]))
    clock.pass(60)
    waiting.tryAgain()
    disk.set { $0.isLocked = false }
    let all = Said(coffee: 2, asked: true, lines: ["a"], byDay: ["mon": 1])
    #expect(opened().1?.read() == .kept(all))
    #expect(onDisk == all && !disk.has("waiting-setup.json"))
  }

  /// The same, and the later one is still there once the phone is unlocked.
  @Test func bothAreAddedWhileTheAppIsThere() throws {
    let (_, file) = try startLocked()
    file.keep(Said(coffee: 2))
    let (waiting, later) = opened()
    later?.keep(Said(lines: ["b"]))
    disk.set { $0.isLocked = false }
    clock.pass(60)
    waiting.tryAgain()
    #expect(onDisk == Said(coffee: 2, asked: true, lines: ["a", "b"], byDay: ["mon": 1]))
  }

  /// The phone is unlocked, and it's full.
  @Test func itsAllThereWhileItWaitsForRoom() throws {
    let (waiting, file) = try startLocked()
    file.keep(Said(coffee: 2))
    disk.set { ($0.isLocked, $0.isFull) = (false, true) }
    clock.pass(60)
    var all = before
    all.coffee = 2
    #expect(file.read() == .kept(all) && onDisk == before)
    disk.set { $0.isFull = false }
    waiting.tryAgain()
    #expect(onDisk == all)
  }

  /// Taking someone away empties the file, so it waits until the rest has been read.
  @Test func nothingIsEmptiedUnseen() throws {
    let (_, file) = try startLocked()
    #expect(!file.keepOnly(Said()))
    disk.set { $0.isLocked = false }
    #expect(onDisk == before && file.read() == .kept(before))
    #expect(file.keepOnly(Said()) && onDisk == Said())
  }

  @Test func withNoFileItIsAllThereIs() throws {
    disk.set { $0.isLocked = true }
    let (waiting, file) = opened()
    guard case .some(.none) = file?.read() else {
      Issue.record("no file was taken for one that's shut")
      return
    }
    #expect(file?.keep(Said(coffee: 2)) == true)
    waiting.tryAgain()
    disk.set { $0.isLocked = false }
    #expect(onDisk == Said(coffee: 2))
  }
}
