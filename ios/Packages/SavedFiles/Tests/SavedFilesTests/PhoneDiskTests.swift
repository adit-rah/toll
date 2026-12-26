import Foundation
import Testing

@testable import SavedFiles

/// The real disk, as far as this machine has one like the phone's.
struct PhoneDiskTests {
  private static func inFolder(_ body: (URL) async throws -> Void) async throws {
    let folder = FileManager.default.temporaryDirectory
      .appending(path: "saved-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: folder) }
    try await body(folder)
  }

  @Test func writesReadsAndDeletes() async throws {
    try await Self.inFolder { folder in
      let kept = folder.appending(path: "kept")
      let store = try #require(SavedStore<Sample>(.lockBook, in: kept))
      guard case .nothing = store.read() else {
        Issue.record("something was there")
        return
      }
      #expect(store.write(StoreTests.old) == .saved)
      #expect(store.write(StoreTests.new) == .saved)
      #expect(store.read().value == StoreTests.new)
      #expect(try FileManager.default.contentsOfDirectory(atPath: kept.path) == ["lock.json"])
      try Data("{\"half".utf8).write(to: kept.appending(path: "lock.json"))
      #expect(store.write(StoreTests.old) == .saved)
      let names = try FileManager.default.contentsOfDirectory(atPath: kept.path).sorted()
      #expect(names == ["lock.aside-1.json", "lock.json"])
      // It was renamed and not written through: the copy is what couldn't be read.
      #expect(
        try Data(contentsOf: kept.appending(path: "lock.aside-1.json")) == Data("{\"half".utf8))
      #expect(store.delete() && store.read().value == nil)
    }
  }

  /// A folder where the file should be can't be read as one, and isn't taken for nothing.
  @Test func whatCantBeOpenedIsntNothing() async throws {
    try await Self.inFolder { folder in
      try FileManager.default.createDirectory(
        at: folder.appending(path: "lock.json/x"), withIntermediateDirectories: true)
      let store = try #require(SavedStore<Sample>(.lockBook, in: folder))
      guard case .shut = store.read() else {
        Issue.record("it was read")
        return
      }
      #expect(store.write(StoreTests.new) == .notNow)
      #expect(PhoneDisk().names(in: folder) == ["lock.json"])
    }
  }

  /// The app, the widget and the monitor at once: no change is lost and no reader sees half.
  @Test func manyWritersLoseNothing() async throws {
    try await Self.inFolder { folder in
      await withTaskGroup(of: Void.self) { group in
        for writer in 0..<6 {
          group.addTask {
            // Each program has its own.
            guard let store = SavedStore<Sample>(.lockBook, in: folder) else { return }
            for turn in 0..<25 {
              let wrote = store.change { sample in
                var new = sample ?? Sample(words: [])
                new.words.append("\(writer)-\(turn)")
                new.count += 1
                sample = new
              }
              #expect(wrote == .saved)
              if store.read().value == nil { Issue.record("half a file was read") }
            }
          }
        }
      }
      let store = try #require(SavedStore<Sample>(.lockBook, in: folder))
      let end = try #require(store.read().value)
      #expect(end.count == 150 && Set(end.words).count == 150)
    }
  }

  /// Half of a new file from before may open less often than this one has to, so it's never reused.
  @Test func aHalfWrittenFileIsNeverReused() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "half-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    try PhoneDisk().make(folder: folder)
    let (half, other) = (folder.appending(path: "a.new"), folder.appending(path: "other"))
    try Data("half".utf8).write(to: half)
    try FileManager.default.linkItem(at: half, to: other)
    try PhoneDisk().put(Data("whole".utf8), at: half, opens: .always, inBackup: false)
    #expect(try Data(contentsOf: half) == Data("whole".utf8))
    #expect(try Data(contentsOf: other) == Data("half".utf8))
  }

  @Test func whatIsAddedGoesToTheEnd() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "end-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appending(path: "lines")
    for text in ["one", " two", " three"] {
      try PhoneDisk().extend(file, by: Data(text.utf8), opens: .afterFirstUnlock)
    }
    #expect(PhoneDisk().look(at: file) == .data(Data("one two three".utf8)))
    #expect(throws: (any Error).self) {
      try PhoneDisk().extend(folder, by: Data("a folder".utf8), opens: .afterFirstUnlock)
    }
  }

  /// Everything but "there's no such file" means there may be one, and then nothing is written over it.
  @Test func aFileThatCantBeOpenedIsntMissing() {
    for code in [CocoaError.fileReadNoPermission, .fileReadUnknown, .fileReadCorruptFile] {
      #expect(!PhoneDisk.isMissing(CocoaError(code)))
    }
    #expect(PhoneDisk.isMissing(CocoaError(.fileReadNoSuchFile)))
    #expect(PhoneDisk.isMissing(CocoaError(.fileNoSuchFile)))
  }
}
