import Foundation
import SavedFiles
import Testing

@testable import Keeping

/// The change that's kept beside its file: what may take its place, and who may take it away.
@Suite struct WaitingCopyTests {
  private let waiting = "/kept/waiting-plan.json"

  /// Saved, then changed while the phone is locked, so that a change waits.
  private func waits(on disk: TestDisk) throws -> BreakerApp {
    let app = try BreakerApp(disk)
    app.store.write(["a": 1])
    disk.set { $0.isLocked = true }
    app.store.write(["a": 2])
    #expect(disk.has("waiting-plan.json"))
    return app
  }

  @Test func onALockedAndFullPhoneTheOlderOneStays() throws {
    let disk = TestDisk()
    let app = try waits(on: disk)
    let older = disk.state.withLock { $0.files[waiting] }
    disk.set { $0.takesNothing = true }
    #expect(app.store.write(["a": 3]) != .saved)
    #expect(disk.state.withLock { $0.files[waiting] } == older)
    #expect(app.store.read().value == ["a": 3])
  }

  /// Written in a shape only the newer version has, inside a note that reads as ever.
  @Test(arguments: [true, false]) func aNewerPlanInAWaitingCopyIsLeftAlone(_ inNow: Bool) throws {
    let disk = TestDisk()
    let newer = Data(#"{"schema":9,"value":{"new":true}}"#.utf8)
    let mine = Data(#"{"schema":1,"value":{"a":1}}"#.utf8)
    let beside = try #require(
      SavedStore<WaitingSave>(.waitingPlan, in: breakerFolder, disk: disk))
    beside.write(WaitingSave(was: inNow ? mine : newer, now: inNow ? newer : mine))
    let kept = disk.state.withLock { $0.files[waiting] }

    let app = try BreakerApp(disk)
    #expect(app.store.read().value == nil)
    // Neither a save that works nor one that doesn't takes its place.
    app.store.write(["a": 4])
    disk.set { $0.isLocked = true }
    app.store.write(["a": 5])
    disk.set { $0.isLocked = false }
    app.waiting.tryAgain()
    #expect(app.store.read().value == ["a": 5])
    #expect(disk.state.withLock { $0.files[waiting] } == kept)
    // What someone wants forgotten may be in it.
    app.store.deleteCopies()
    #expect(!disk.has("waiting-plan.json"))
  }

  @Test func aChangeOverAFileNobodyCanReadIsKeptToo() throws {
    let disk = TestDisk()
    disk.set { $0.files["/kept/plan.json"] = Data("half of".utf8) }
    let app = try BreakerApp(disk)
    #expect(app.store.read().value == nil)
    disk.set { $0.isLocked = true }
    app.store.write(["a": 2])
    #expect(disk.has("waiting-plan.json"))
    disk.set { $0.isLocked = false }
    #expect(try BreakerApp(disk).store.read().value == ["a": 2])
    #expect(disk.has("plan.json") && !disk.has("waiting-plan.json"))
  }

  /// Someone has saved something since, or deleted the file.
  @Test(arguments: [nil, #"{"schema":1,"value":{"a":7}}"#])
  func aChangeOverABrokenFileIsOutOfDateOnceItsMended(_ since: String?) throws {
    let disk = TestDisk()
    disk.set { $0.files["/kept/plan.json"] = Data("half of".utf8) }
    let app = try BreakerApp(disk)
    _ = app.store.read()
    disk.set { $0.isLocked = true }
    app.store.write(["a": 2])
    disk.set {
      $0.isLocked = false
      $0.files["/kept/plan.json"] = since.map { Data($0.utf8) }
    }
    #expect(try BreakerApp(disk).store.read().value == (since == nil ? nil : ["a": 7]))
    #expect(!disk.has("waiting-plan.json"))
  }

  /// It couldn't be opened when something newer was saved, and mustn't come back over it.
  @Test func oneThatCouldntBeOpenedGivesWayToWhatWasSavedSince() throws {
    let disk = SlyDisk()
    _ = try waits(on: disk.inner)
    disk.inner.set { $0.isLocked = false }
    disk.hidden.withLock { $0 = "waiting-plan.json" }
    let app = try BreakerApp(disk)
    #expect(app.store.write(["a": 3]) == .saved)
    #expect(app.store.write(["a": 1]) == .saved)
    disk.hidden.withLock { $0 = nil }
    #expect(app.store.read().value == ["a": 1])
    #expect(!disk.inner.has("waiting-plan.json"))
  }
}

/// "Delete everything" shuts the way to the disk first.
@Suite struct DoorTests {
  /// The write was stuck, everything was deleted, and then the write went through.
  @Test func aWriteThatEndsAfterTheDoorShutLeavesNothing() throws {
    let disk = SlyDisk()
    let app = try BreakerApp(disk)
    disk.beforeThePutEnds.withLock { $0 = { [app] in app.waiting.shut() } }
    app.store.write(["a": 1])
    #expect(disk.inner.state.withLock { $0.files.isEmpty })
  }

  /// Written whole, and not yet in its place.
  @Test func aFileOnItsWayToItsPlaceNeverGetsThere() throws {
    let disk = SlyDisk()
    let app = try BreakerApp(disk)
    #expect(app.store.write(["a": 1]) == .saved)
    disk.inner.set { $0.isLocked = true }
    // The waiting copy is looked at once it's written.
    disk.whenLookedAt.withLock {
      $0 = { [app] name in
        guard name.hasSuffix(".new") else { return }
        app.waiting.shut()
        disk.inner.set { $0.files = [:] }
      }
    }
    app.store.write(["a": 2])
    #expect(disk.inner.state.withLock { $0.files.isEmpty })
  }
}
