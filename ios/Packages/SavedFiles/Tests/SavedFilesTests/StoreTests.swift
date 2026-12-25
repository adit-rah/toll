import Foundation
import Promises
import Testing

@testable import SavedFiles

struct Sample: Codable, Sendable, Equatable {
  var words: [String]
  var count = 0
}

struct StoreTests {
  static let folder = URL(filePath: "/shared/kept")
  static let file = "/shared/kept/lock.json"
  static let old = Sample(words: ["old"], count: 1)
  static let new = Sample(words: ["new"], count: 2)

  static func store(
    _ disk: any Disk, _ saved: Saved = .lockBook, _ format: Format<Sample> = Format()
  ) throws -> SavedStore<Sample> {
    try #require(SavedStore<Sample>(saved, in: folder, format: format, disk: disk))
  }

  @Test func onlyAFileOnTheListCanBeWritten() {
    func can(_ saved: Saved) -> Bool { SavedStore<Sample>(saved, in: Self.folder) != nil }
    #expect(can(.plan) && can(.lockBook))
    #expect(!can(.whichPhone))
    // The earlier app's are never written.
    #expect(Saved.earlier.allSatisfy { !can($0) })
  }

  @Test func whatsWrittenIsReadBackAndMadeAsTheListSays() throws {
    let disk = PretendDisk()
    for (saved, name) in [
      (Saved.lockBook, "lock.json"), (.plan, "plan.json"), (.settings, "settings.json"),
    ] {
      let store = try Self.store(disk, saved)
      #expect(store.write(Self.old) == .saved)
      #expect(store.read().value == Self.old)
      let file = try #require(disk.files["/shared/kept/\(name)"])
      #expect(file.opens == saved.opens && file.inBackup == saved.file.inBackup)
    }
    #expect(disk.files.count == 3)
  }

  /// Whatever step it dies at, the file is the old one or the new one, and the next write works.
  @Test func dyingAtAnyStepLeavesAWholeFile() throws {
    for start in ["whole", "broken", "nothing"] {
      for step in 1...8 {
        for trouble in [PretendDisk.Trouble.stopsAt(step), .failsAt(step)] {
          let disk = PretendDisk()
          let store = try Self.store(disk)
          if start == "whole" { store.write(Self.old) }
          if start == "broken" { disk.put("{\"sche", at: Self.file) }
          disk.set(trouble)
          let wrote = store.write(Self.new)
          disk.set(.none)
          let found = store.read()
          if wrote == .saved {
            #expect(found.value == Self.new)
          } else {
            switch start {
            case "whole": #expect(found.value == Self.old)
            case "broken": #expect(disk.files[Self.file]?.data == Data("{\"sche".utf8))
            default: if case .nothing = found {} else { Issue.record("half a file") }
            }
          }
          if start == "broken" {
            #expect(disk.files.values.contains { $0.data == Data("{\"sche".utf8) })
          }
          #expect(store.write(Self.new) == .saved)
          #expect(store.read().value == Self.new)
          #expect(!disk.files.keys.contains { $0.hasSuffix(".new") })
        }
      }
    }
  }

  @Test func aFullDiskKeepsTheOldFileAndSaysSo() throws {
    let disk = PretendDisk()
    let store = try Self.store(disk)
    store.write(Self.old)
    disk.set(.full)
    for _ in 0..<5 { #expect(store.write(Self.new) == .failed) }
    #expect(store.read().value == Self.old)
    #expect(disk.files.count == 1)
  }

  @Test func whatCantBeReadIsKeptAndNeverPilesUp() throws {
    let disk = PretendDisk()
    let store = try Self.store(disk)
    for round in 1...6 {
      disk.put("broken \(round)", at: Self.file)
      guard case .unreadable = store.read() else {
        Issue.record("it was read")
        return
      }
      #expect(store.write(Self.new) == .saved)
    }
    let kept = disk.files.filter { $0.key != Self.file }.values
      .map { String(decoding: $0.data, as: UTF8.self) }.sorted()
    #expect(kept == ["broken 1", "broken 5", "broken 6"])
    #expect(
      disk.files.keys.allSatisfy {
        Saved.lockBook.covers(fileNamed: URL(filePath: $0).lastPathComponent)
      })
  }

  @Test func aFullDiskDoesntKeepTheSameThingTwice() throws {
    let disk = PretendDisk()
    let store = try Self.store(disk)
    disk.put("broken", at: Self.file)
    disk.set(.full)
    for _ in 0..<4 { store.write(Self.new) }
    #expect(disk.files.keys.sorted() == ["/shared/kept/lock.aside-1.json", Self.file])
    #expect(disk.files[Self.file]?.data == Data("broken".utf8))
  }

  @Test func aLockedPhoneIsNeverTakenForAnEmptyOne() throws {
    let disk = PretendDisk()
    let plan = try Self.store(disk, .plan)
    let lock = try Self.store(disk, .lockBook)
    plan.write(Self.old)
    lock.write(Self.old)
    disk.lock(true)
    guard case .shut = plan.read() else {
      Issue.record("it was read")
      return
    }
    #expect(plan.write(Self.new) == .notNow)
    var asked = false
    #expect(plan.change { _ in asked = true } == .notNow)
    #expect(!asked)
    // The lock works before the phone is first unlocked.
    #expect(lock.read().value == Self.old && lock.write(Self.new) == .saved)
    disk.lock(false)
    #expect(plan.read().value == Self.old && disk.files.count == 2)
  }

  @Test func anOlderAppOnlyReadsWhatANewerOneWrote() throws {
    let disk = PretendDisk()
    let newer = try Self.store(disk, .lockBook, Format(schema: 2))
    newer.write(Self.old)
    let before = disk.files
    let store = try Self.store(disk)
    guard case .newer = store.read() else {
      Issue.record("it was read")
      return
    }
    #expect(store.write(Self.new) == .newer)
    #expect(disk.files == before)
    // Back on the newer version nothing was lost, and only deleting removes it.
    #expect(newer.read().value == Self.old)
    #expect(store.delete() && disk.files.isEmpty)
  }

  @Test func everyOldFormatGoesThroughItsSteps() throws {
    let format = Format<Sample>(
      schema: 3,
      steps: [
        1: { old in
          var new = old
          new["words"] = [old["word"] as? String ?? ""]
          return new
        },
        2: { old in
          var new = old
          new["count"] = (old["words"] as? [String])?.count ?? 0
          return new
        },
      ])
    let disk = PretendDisk()
    let store = try Self.store(disk, .lockBook, format)
    for written in [
      "{\"word\":\"a\"}", "{\"schema\":1,\"word\":\"a\"}",
      "{\"schema\":1,\"value\":{\"word\":\"a\"}}",
      "{\"schema\":2,\"value\":{\"words\":[\"a\"]}}",
      "{\"schema\":3,\"value\":{\"words\":[\"a\"],\"count\":1}}",
    ] {
      disk.put(written, at: Self.file)
      #expect(store.read().value == Sample(words: ["a"], count: 1), "\(written)")
    }
    let missing = try Self.store(disk, .lockBook, Format(schema: 3))
    disk.put("{\"word\":\"a\"}", at: Self.file)
    guard case .unreadable = missing.read() else {
      Issue.record("a step is missing, and nobody noticed")
      return
    }
  }

  @Test func changingNothingWritesNothing() throws {
    let disk = PretendDisk()
    let store = try Self.store(disk)
    #expect(store.change { _ in } == .saved)
    #expect(disk.files.isEmpty)
  }

  @Test func deletingTakesEveryCopy() throws {
    let disk = PretendDisk()
    let store = try Self.store(disk)
    disk.put("broken", at: Self.file)
    store.write(Self.new)
    disk.put("half", at: Self.file + ".new")
    disk.put("other", at: "/shared/kept/plan.json")
    #expect(store.delete())
    #expect(disk.files.keys.sorted() == ["/shared/kept/plan.json"])
  }
}
