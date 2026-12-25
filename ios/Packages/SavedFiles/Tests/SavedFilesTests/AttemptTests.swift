import Foundation
import Synchronization
import Testing

@testable import SavedFiles

/// A step that stops the app, and what the next openings do.
struct AttemptTests {
  private static let folder = URL(filePath: "/shared/kept")
  private static let path = "/shared/kept/plan.json"
  private static let old = #"{"schema":1,"value":{"words":["a"]}}"#

  /// The app opens and reads the file. `stops` is a run that ends in the middle of the step: whatever
  /// was on the disk then is what the next one finds.
  private static func open(
    _ disk: PretendDisk, run: Int32, build: String = "1", stops: Bool = false
  ) throws -> SavedStore<Sample>.Reading {
    let before = Mutex<[String: PretendDisk.File]?>(nil)
    let format = Format<Sample>(
      schema: 2,
      steps: [
        1: { old in
          before.withLock { $0 = disk.files }
          return old.merging(["count": 5]) { first, _ in first }
        }
      ])
    let store = try #require(
      SavedStore(.plan, in: folder, format: format, disk: disk, run: .init(build: build, id: run)))
    let read = store.read()
    if stops, let there = before.withLock({ $0 }) { disk.become(there) }
    return read
  }
  private static func disk() -> PretendDisk {
    let disk = PretendDisk()
    disk.put(old, at: path)
    return disk
  }

  @Test func aReadThatEndsLeavesNothing() throws {
    let disk = Self.disk()
    for run in 1...5 {
      #expect(try Self.open(disk, run: Int32(run)).value == Sample(words: ["a"], count: 5))
      #expect(disk.files.count == 1)
    }
  }

  @Test func stoppedTwiceTheFileIsLeftAloneAndTheAppOpens() throws {
    let disk = Self.disk()
    // Once can be iPhone's doing.
    _ = try Self.open(disk, run: 1, stops: true)
    _ = try Self.open(disk, run: 2, stops: true)
    guard case .shut = try Self.open(disk, run: 3) else {
      Issue.record("the app would stop once more")
      return
    }
    #expect(disk.files[Self.path]?.data == Data(Self.old.utf8))
    // The next version may have put it right.
    #expect(try Self.open(disk, run: 4, build: "2").value != nil)
    #expect(disk.files.count == 1)
  }

  @Test func nothingIsWrittenOverAFileThatsLeftAlone() throws {
    let disk = Self.disk()
    for run in 1...2 { _ = try Self.open(disk, run: Int32(run), stops: true) }
    let format = Format<Sample>(schema: 2, steps: [1: { $0 }])
    let store = try #require(
      SavedStore(
        .plan, in: Self.folder, format: format, disk: disk, run: .init(build: "1", id: 3)))
    #expect(store.write(Sample(words: ["b"])) == .notNow)
    #expect(disk.files[Self.path]?.data == Data(Self.old.utf8))
    // Until someone asks for it, or deletes everything.
    Folders(shared: URL(filePath: "/shared")).tryAgain(disk: disk)
    #expect(try Self.open(disk, run: 4).value != nil)
  }

  @Test func oneStopIsForgottenOnceItWorks() throws {
    let disk = Self.disk()
    _ = try Self.open(disk, run: 1, stops: true)
    _ = try Self.open(disk, run: 2)
    _ = try Self.open(disk, run: 3, stops: true)
    #expect(try Self.open(disk, run: 4).value != nil)
  }

  @Test func twoReadersInOneRunDontCountEachOther() throws {
    let disk = Self.disk()
    for _ in 1...4 { _ = try Self.open(disk, run: 1, stops: true) }
    #expect(try Self.open(disk, run: 1).value != nil)
  }

  @Test func aFullDiskOnlyMeansNoMark() throws {
    let disk = Self.disk()
    disk.set(.full)
    #expect(try Self.open(disk, run: 1).value != nil)
  }

  @Test func aWholeFileIsReadWithoutAMark() throws {
    let disk = PretendDisk()
    disk.put(#"{"schema":2,"value":{"words":["a"],"count":1}}"#, at: Self.path)
    #expect(try Self.open(disk, run: 1).value != nil && disk.steps == 0)
  }
}
