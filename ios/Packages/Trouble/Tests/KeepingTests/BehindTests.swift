import Foundation
import SavedFiles
import Synchronization
import Testing

@testable import Keeping

private let folder = URL(filePath: "/kept")
private typealias Choices = [String: Int]

/// A disk that writes nothing until it's let go of.
private final class StuckDisk: Disk {
  let under = TestDisk()
  private let isStuck = Mutex(false)
  let order = Mutex<[String]>([])
  func stick(_ on: Bool) { isStuck.withLock { $0 = on } }
  private func wait() {
    while isStuck.withLock({ $0 }) { Thread.sleep(forTimeInterval: 0.001) }
  }
  func look(at url: URL) -> OnDisk { under.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    wait()
    order.withLock { $0.append(url.lastPathComponent) }
    try under.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func move(_ url: URL, over other: URL) throws { try under.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try under.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { under.changed(url) }
  func remove(_ url: URL) throws {
    wait()
    try under.remove(url)
  }
  func names(in folder: URL) -> [String]? { under.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws {}
  func hold(_ url: URL, _ body: () -> Void) -> Bool { under.hold(url, body) }
}

private struct App {
  let disk = StuckDisk()
  let waiting = Waiting(clock: { Date() })
  let behind = Behind()
  let files: BehindFiles

  init() {
    let waiting = waiting
    files = BehindFiles(KeptFiles(disk: disk) { waiting }, behind) { waiting.door }
  }
  func open(_ saved: Saved) throws -> any Storing<[String: Int]> {
    try #require(files.open(saved, in: folder, format: Format<Choices>()))
  }
  func onDisk(_ saved: Saved) -> [String: Int]? {
    SavedStore<Choices>(saved, in: folder, disk: disk.under)?.read().value
  }
}

@Suite struct BehindTests {
  @Test func aChangeIsThereForEveryoneBeforeTheDiskHasIt() async throws {
    let app = App()
    let file = try app.open(.choices)
    app.disk.stick(true)
    #expect(file.write(["a": 1]) == .saved)
    #expect(try app.open(.choices).read().value == ["a": 1])
    #expect(app.onDisk(.choices) == nil)
    for count in 2...9 { file.change { $0?["a"] = count } }
    app.disk.stick(false)
    await app.behind.settled()
    #expect(app.onDisk(.choices) == ["a": 9])
    // The first was on its way, and the rest became one.
    #expect(app.disk.order.withLock { $0.count } <= 2)
  }

  @Test func whatGoesTogetherIsWrittenInTheOrderItWasAsked() async throws {
    let app = App()
    app.behind.hold(BehindFiles.answers)
    #expect(try app.open(.setup).write(["done": 1]) == .saved)
    #expect(try app.open(.plan).write(["lock": 1]) == .saved)
    #expect(app.disk.order.withLock { $0 } == [])
    app.behind.letGo(BehindFiles.answers)
    await app.behind.settled()
    #expect(app.disk.order.withLock { $0 } == ["setup.json.new", "plan.json.new"])
  }

  @Test func oneSlowFileHoldsNoOther() async throws {
    let app = App()
    app.behind.hold(BehindFiles.answers)
    _ = try app.open(.plan).write(["lock": 1])
    _ = try app.open(.choices).write(["a": 1])
    for _ in 0..<500 where app.onDisk(.choices) == nil {
      try await Task.sleep(for: .milliseconds(2))
    }
    #expect(app.onDisk(.choices) == ["a": 1] && app.onDisk(.plan) == nil)
    app.behind.letGo(BehindFiles.answers)
    await app.behind.settled()
    #expect(app.onDisk(.plan) == ["lock": 1])
  }

  @Test func aSaveThatFailsIsToldKeptAndTriedAgain() async throws {
    let app = App()
    let told = Mutex(0)
    app.behind.whenUnsaved { told.withLock { $0 += 1 } }
    let file = try app.open(.choices)
    app.disk.under.set { $0.isFull = true }
    _ = file.write(["a": 1])
    await app.behind.settled()
    #expect(told.withLock { $0 } == 1 && app.waiting.unsaved().map { $0.file } == ["choices.json"])
    #expect(file.read().value == ["a": 1])
    app.disk.under.set { $0.isFull = false }
    app.waiting.tryAgain()
    #expect(app.onDisk(.choices) == ["a": 1])
  }

  @Test func deletingAndWritingAgainLeavesOnlyTheNew() async throws {
    let app = App()
    let file = try app.open(.choices)
    _ = file.write(["a": 1])
    await app.behind.settled()
    #expect(file.delete() && file.read().value == nil)
    _ = file.write(["b": 2])
    await app.behind.settled()
    #expect(app.onDisk(.choices) == ["b": 2])
  }

  /// "Delete everything" came between the tap and the save.
  @Test func nothingIsPutBackOnceEverythingIsBeingDeleted() async throws {
    let app = App()
    let file = try app.open(.choices)
    app.disk.stick(true)
    _ = file.write(["a": 1])
    app.waiting.shut()
    app.disk.stick(false)
    await app.behind.settled()
    #expect(app.onDisk(.choices) == nil)
    #expect(file.read().value == nil && file.write(["a": 2]) != .saved)
  }

  /// One that can't be opened yet isn't taken for empty.
  @Test func aFileNobodyHasSeenIsNotWrittenOver() async throws {
    let app = App()
    _ = SavedStore<Choices>(.choices, in: folder, disk: app.disk.under)?.write(["old": 1])
    app.disk.under.set { $0.isLocked = true }
    let file = try app.open(.choices)
    #expect(file.isUnseen)
    file.change { $0 = ["new": 1] }
    await app.behind.settled()
    app.disk.under.set { $0.isLocked = false }
    #expect(app.onDisk(.choices)?["old"] == 1)
  }

  /// A file someone is told about when it can't be saved answers as it always did.
  @Test func aFileThatIsAnsweredForWaitsForItsDisk() throws {
    let app = App()
    app.disk.under.set { $0.isFull = true }
    #expect(try app.open(.friendsList).write(["a": 1]) != .saved)
  }
}
