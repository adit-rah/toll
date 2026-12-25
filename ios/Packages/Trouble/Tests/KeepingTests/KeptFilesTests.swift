import Foundation
import SavedFiles
import Synchronization
import Testing

@testable import Keeping

private typealias Choices = [String: Int]

/// The app's one way to its files, for someone who outlives the start they came with.
@Suite struct KeptFilesTests {
  /// One opening of the app. `deleted` puts in what the next start writes through.
  private final class Opened: Sendable {
    private let now: Mutex<Waiting>
    let disk: TestDisk
    let clock: TestClock

    init(_ disk: TestDisk, _ clock: TestClock = .init()) {
      (self.disk, self.clock) = (disk, clock)
      now = Mutex(Waiting(clock: { clock.now }))
    }
    var waiting: Waiting { now.withLock { $0 } }
    var files: KeptFiles { KeptFiles(disk: disk) { self.waiting } }
    func deleted() {
      waiting.shut()
      disk.set { $0.files = [:] }
      let clock = clock
      now.withLock { $0 = Waiting(clock: { clock.now }) }
    }
    func answers(_ row: Saved = .setup) throws -> AnswersFile<Choices> {
      try #require(AnswersFile(row, kept: breakerFolder, files: files))
    }
  }

  private func onDisk(_ row: Saved, _ disk: TestDisk) -> Choices? {
    AnswersFile<Choices>(row, kept: breakerFolder, disk: disk)?.read().value
  }

  @Test(arguments: [Saved.setup, .health, .night, .alarm, .leaving, .sunday, .keptTimes, .roughDay])
  func whatSomeoneAnsweredOnAFullPhoneIsSavedOnceThereIsRoom(_ row: Saved) throws {
    let app = Opened(TestDisk())
    let file = try app.answers(row)
    #expect(file.keep(["a": 1]))
    app.disk.set { $0.isFull = true }
    #expect(!file.keep(["a": 2]))
    #expect(file.read() == .kept(["a": 2]))
    #expect(app.waiting.unsaved().map(\.file) == [row.file.id])
    app.disk.set { $0.isFull = false }
    app.waiting.tryAgain()
    #expect(onDisk(row, app.disk) == ["a": 2] && app.waiting.unsaved().isEmpty)
  }

  /// The phone was locked, and iPhone closed the app before it was unlocked.
  @Test func itsThereAtTheNextOpening() throws {
    let disk = TestDisk()
    let file = try Opened(disk).answers()
    file.keep(["a": 1])
    disk.set { $0.isLocked = true }
    file.keep(["a": 2])
    #expect(disk.has("waiting-setup.json"))
    disk.set { $0.isLocked = false }
    #expect(try Opened(disk).answers().read() == .kept(["a": 2]))
    #expect(onDisk(.setup, disk) == ["a": 2] && !disk.has("waiting-setup.json"))
  }

  /// "Someone to call" is taken away on a full phone: whoever it was is gone from every file, and what
  /// stays is saved later without anyone asking again.
  @Test func whatIsTakenAwayIsGoneFromWhatWaitsToo() throws {
    let app = Opened(TestDisk())
    let file = try app.answers(.night)
    file.keep(["old": 1])
    app.disk.set { $0.isLocked = true }
    file.keep(["old": 2])
    app.disk.set { ($0.isLocked, $0.isFull) = (false, true) }
    #expect(file.keepOnly([:]))
    #expect(app.disk.state.withLock { $0.files.isEmpty })
    #expect(file.read() == .kept([:]))
    app.disk.set { $0.isFull = false }
    app.waiting.tryAgain()
    #expect(onDisk(.night, app.disk) == [:])
  }

  /// The one who keeps it is made once for the running app. What it held isn't written again, and what
  /// it's told afterwards is.
  @Test func aFileThatOutlivesADeletionStartsOver() throws {
    let app = Opened(TestDisk())
    let file = try app.answers()
    file.keep(["a": 1])
    app.disk.set { $0.isFull = true }
    file.keep(["a": 2])
    app.disk.set { $0.isFull = false }
    app.deleted()
    #expect(file.read() == .none)
    app.waiting.tryAgain()
    #expect(app.disk.state.withLock { $0.files.isEmpty })
    #expect(file.keep(["b": 1]) && onDisk(.setup, app.disk) == ["b": 1])
  }

  /// Neither a file whose saves wait nor one whose don't.
  @Test(arguments: [Saved.setup, .nights]) func onceShutNothingIsWritten(_ row: Saved) throws {
    let app = Opened(TestDisk())
    let file = try #require(app.files.open(row, in: breakerFolder, format: Format<Choices>()))
    app.waiting.shut()
    #expect(file.write(["a": 1]) == .notNow)
    #expect(file.change { $0 = ["a": 1] } == .notNow)
    #expect(!file.delete() && file.reshape() == .notNow)
    guard case .shut = file.read() else {
      Issue.record("it was read while everything was being deleted")
      return
    }
    #expect(throws: (any Error).self) {
      try app.files.disk.put(Data(), at: breakerFolder, opens: .always, inBackup: false)
    }
    #expect(app.disk.state.withLock { $0.files.isEmpty })
  }

  @Test func aChangeGoesOnTopOfWhatWaits() throws {
    let app = Opened(TestDisk())
    let file = try #require(app.files.open(.zones, in: breakerFolder, format: Format<Choices>()))
    #expect(file.change { $0 = ["a": 1] } == .saved)
    app.disk.set { $0.isFull = true }
    file.change { $0?["b"] = 2 }
    app.clock.pass(60)
    file.change { $0?["c"] = 3 }
    #expect(file.read().value == ["a": 1, "b": 2, "c": 3])
    #expect(file.reshape() == .notNow)
    app.disk.set { $0.isFull = false }
    app.waiting.tryAgain()
    #expect(onDisk(.zones, app.disk) == ["a": 1, "b": 2, "c": 3])
    // Leaving it nil writes nothing.
    let writes = app.disk.writes
    #expect(file.change { $0 = nil } == .saved && app.disk.writes == writes)
  }

  @Test func aLockedFileIsNeverTakenForNone() throws {
    let app = Opened(TestDisk())
    let file = try app.answers(.health)
    file.keep(["a": 1])
    app.disk.set { $0.isLocked = true }
    #expect(try Opened(app.disk).answers(.health).read() == .unread)
  }
}
