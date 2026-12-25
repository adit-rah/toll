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
}
