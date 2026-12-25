import Foundation
import SavedFiles
import Testing

@testable import Keeping

private let folder = URL(filePath: "/kept")
private typealias Choices = [String: Int]

/// One opening of the app: its stores, on a disk that outlives it.
private struct Opened {
  let waiting: Waiting
  let store: KeptStore<[String: Int]>

  init(_ disk: TestDisk, _ clock: TestClock = .init(), join: Join<[String: Int]> = .whole()) throws
  {
    waiting = Waiting(clock: { clock.now })
    let plan = try #require(SavedStore<Choices>(.plan, in: folder, disk: disk))
    let beside = try #require(SavedStore<WaitingSave>(.waitingPlan, in: folder, disk: disk))
    store = try #require(waiting.keep(plan, beside: beside, join: join))
  }
}

/// What's in the file, as anyone else would read it.
private func file(_ disk: TestDisk) -> [String: Int]? {
  SavedStore<[String: Int]>(.plan, in: folder, disk: disk)?.read().value
}
private func someoneElse(_ disk: TestDisk, writes value: [String: Int]) {
  SavedStore<[String: Int]>(.plan, in: folder, disk: disk)?.write(value)
}

/// By entry: what changed goes in, and the rest stays as it is there.
private let byEntry = Join<[String: Int]>.changes { was, now, there in
  var all = there ?? [:]
  for (key, value) in now where was?[key] != value { all[key] = value }
  for key in (was ?? [:]).keys where now[key] == nil { all[key] = nil }
  return all
}

@Suite struct KeptStoreTests {
  @Test func onAGoodDiskNothingWaits() throws {
    let disk = TestDisk()
    let app = try Opened(disk)
    #expect(app.store.write(["a": 1]) == .saved)
    #expect(file(disk) == ["a": 1])
    #expect(app.waiting.unsaved().isEmpty && !disk.has("waiting-plan.json"))
  }

  @Test func onAFullDiskThePageShowsWhatTheyChoseAndTheCallerIsTold() throws {
    let (disk, clock) = (TestDisk(), TestClock())
    let app = try Opened(disk, clock)
    app.store.write(["a": 1])
    disk.set { $0.isFull = true }
    #expect(app.store.write(["a": 2]) == .failed)
    #expect(app.store.write(["a": 3]) == .failed)
    #expect(app.store.read().value == ["a": 3])
    #expect(file(disk) == ["a": 1])
    #expect(app.waiting.unsaved().map(\.file) == ["plan.json"])

    disk.set { $0.isFull = false }
    app.waiting.tryAgain()
    #expect(file(disk) == ["a": 3])
    #expect(app.waiting.unsaved().isEmpty && !disk.has("waiting-plan.json"))
  }

  /// The plan saves at every look, and a full disk isn't asked each time.
  @Test func theSameThingIsntTriedAtEveryLook() throws {
    let (disk, clock) = (TestDisk(), TestClock())
    let app = try Opened(disk, clock)
    disk.set { $0.isFull = true }
    app.store.write(["a": 1])
    let tries = disk.writes
    for _ in 0..<50 { #expect(app.store.write(["a": 1]) == .failed) }
    #expect(disk.writes == tries)
    clock.pass(6)
    disk.set { $0.isFull = false }
    #expect(app.store.write(["a": 1]) == .saved)
  }

  /// Chosen while the phone locks, and iPhone closes the app before it opens again.
  @Test func whatWaitedOutlivesTheApp() throws {
    let disk = TestDisk()
    let first = try Opened(disk)
    first.store.write(["a": 1])
    disk.set { $0.isLocked = true }
    #expect(first.store.write(["a": 2]) == .notNow)
    // The older note can't be opened then, and the newest wins all the same.
    #expect(first.store.write(["a": 3]) == .notNow)
    #expect(disk.has("waiting-plan.json"))
    disk.set { $0.isLocked = false }
    #expect(file(disk) == ["a": 1])

    let second = try Opened(disk)
    #expect(second.store.read().value == ["a": 3])
    #expect(file(disk) == ["a": 3] && !disk.has("waiting-plan.json"))
  }

  /// The app stopped after saving and before the note was gone. They've changed it back since.
  @Test func anOldNoteNeverComesBackOverSomethingNewer() throws {
    let disk = TestDisk()
    let first = try Opened(disk)
    first.store.write(["a": 1])
    disk.set { $0.isLocked = true }
    first.store.write(["a": 2])
    disk.set { $0.isLocked = false }
    someoneElse(disk, writes: ["a": 5])
    #expect(try Opened(disk).store.read().value == ["a": 5])
    #expect(!disk.has("waiting-plan.json"))
  }

  @Test func whatWasDeletedStaysDeleted() throws {
    let disk = TestDisk()
    let first = try Opened(disk)
    first.store.write(["a": 1])
    disk.set { $0.isLocked = true }
    first.store.write(["a": 2])
    disk.set {
      $0.isLocked = false
      $0.files["/kept/plan.json"] = nil
    }
    #expect(try Opened(disk).store.read().value == nil)
    #expect(!disk.has("plan.json") && !disk.has("waiting-plan.json"))
  }

  @Test func deletingTheFileDropsWhatWaited() throws {
    let disk = TestDisk()
    let app = try Opened(disk)
    disk.set { $0.isFull = true }
    app.store.write(["a": 2])
    disk.set { $0.isFull = false }
    app.store.delete()
    app.waiting.tryAgain()
    #expect(app.store.read().value == nil && !disk.has("plan.json"))
  }

  /// "Delete everything" shuts them first, and then takes the files.
  @Test func onceShutNothingIsEverPutBack() throws {
    let disk = TestDisk()
    let app = try Opened(disk)
    disk.set { $0.isFull = true }
    app.store.write(["a": 2])
    app.waiting.shut()
    disk.set {
      $0.isFull = false
      $0.files = [:]
    }
    app.waiting.tryAgain()
    #expect(app.store.write(["a": 3]) == .notNow)
    #expect(app.store.read().value == nil)
    #expect(disk.state.withLock { $0.files.isEmpty })
    #expect(app.waiting.unsaved().isEmpty)
    let messages = try #require(SavedStore<Choices>(.messages, in: folder, disk: disk))
    let beside = try #require(SavedStore<WaitingSave>(.waitingMessages, in: folder, disk: disk))
    #expect(app.waiting.keep(messages, beside: beside, join: .whole()) == nil)
  }

  /// Something else writes the file too: what it added stays, and so does what someone changed here.
  @Test func aChangeGoesOnTopOfWhatOthersWrote() throws {
    let disk = TestDisk()
    someoneElse(disk, writes: ["a": 1, "b": 1, "c": 1])
    let first = try Opened(disk, join: byEntry)
    #expect(first.store.read().value == ["a": 1, "b": 1, "c": 1])
    disk.set { $0.isLocked = true }
    #expect(first.store.write(["a": 2, "b": 1]) == .notNow)
    disk.set { $0.isLocked = false }
    someoneElse(disk, writes: ["a": 1, "b": 7, "c": 1, "d": 4])

    let second = try Opened(disk, join: byEntry)
    #expect(second.store.read().value == ["a": 2, "b": 7, "d": 4])
    #expect(!disk.has("waiting-plan.json"))
  }

  /// What the others wrote isn't in the page's own copy, and saving that doesn't take it out.
  @Test func savingTwiceKeepsWhatOthersWrote() throws {
    let disk = TestDisk()
    let app = try Opened(disk, join: byEntry)
    app.store.write(["a": 1])
    someoneElse(disk, writes: ["a": 1, "b": 1])
    app.store.write(["a": 2])
    app.store.write(["a": 3])
    #expect(file(disk) == ["a": 3, "b": 1])
  }

  /// Only that version may change it, so nothing waits to do so.
  @Test func aFileFromANewerVersionIsLeftAlone() throws {
    let disk = TestDisk()
    let newer = Data(#"{"schema":99,"value":{"a":9}}"#.utf8)
    disk.set { $0.files["/kept/plan.json"] = newer }
    let app = try Opened(disk)
    #expect(app.store.write(["a": 1]) == .newer)
    #expect(app.waiting.unsaved().isEmpty && !disk.has("waiting-plan.json"))
    #expect(disk.state.withLock { $0.files["/kept/plan.json"] } == newer)
  }

  @Test func aNoteNobodyCanReadIsLetGo() throws {
    let disk = TestDisk()
    someoneElse(disk, writes: ["a": 1])
    disk.set { $0.files["/kept/waiting-plan.json"] = Data("half of".utf8) }
    #expect(try Opened(disk).store.read().value == ["a": 1])
    #expect(!disk.has("waiting-plan.json"))
  }

  /// Said once by whoever read it, however often it's read, and gone with the parts.
  @Test func aFileNobodyCanReadIsNoticed() throws {
    let (disk, clock) = (TestDisk(), TestClock())
    disk.set { $0.files["/kept/plan.json"] = Data("half of".utf8) }
    let (app, noticed) = (try Opened(disk, clock), clock.now)
    #expect(app.waiting.lost().isEmpty)
    _ = app.store.read()
    clock.pass(60)
    _ = app.store.read()
    #expect(app.waiting.lost() == [Lost(file: "plan.json", at: noticed)])
    app.waiting.shut()
    #expect(app.waiting.lost().isEmpty)
  }

  /// Someone wants something forgotten, and an older note may have it.
  @Test func forgettingCopiesLeavesOnlyTheNewest() throws {
    let disk = TestDisk()
    let app = try Opened(disk)
    app.store.write(["a": 1])
    disk.set { $0.isLocked = true }
    app.store.write(["secret": 7])
    disk.set { $0.isLocked = false }
    disk.set { $0.takesNothing = true }
    app.store.write(["a": 2])
    app.store.deleteCopies()
    #expect(!disk.has("waiting-plan.json"))
    disk.set { $0.takesNothing = false }
    app.waiting.tryAgain()
    #expect(file(disk) == ["a": 2])
  }
}

@Suite struct ErrorNumberTests {
  @Test func theDeepestNumberIsSaidAndNoneOfTheWords() {
    let full = NSError(domain: "NSPOSIXErrorDomain", code: 28)
    let outer = NSError(
      domain: "NSCocoaErrorDomain", code: 640,
      userInfo: [NSUnderlyingErrorKey: full, NSFilePathErrorKey: "/private/plan.json"])
    #expect(NotingDisk.number(of: outer) == "NSPOSIXErrorDomain 28")
    #expect(NotingDisk.number(of: CocoaError(.fileWriteUnknown)) == "NSCocoaErrorDomain 512")
  }
}
