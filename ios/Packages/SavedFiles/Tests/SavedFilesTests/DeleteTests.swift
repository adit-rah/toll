import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles

struct DeleteTests {
  static let shared = URL(filePath: "/shared")
  static let folders = Folders(shared: shared, own: URL(filePath: "/own"))
  static let now = Date(timeIntervalSince1970: 1_800_000_000)

  /// One file for every file on the list, and what isn't on it.
  static func full() -> PretendDisk {
    let disk = PretendDisk()
    for saved in Saved.all {
      guard let folder = folders.folder(for: saved.place), let name = saved.name.text else {
        continue
      }
      disk.put("{}", at: folder.appendingPathComponent(name).path)
    }
    for path in [
      "/shared/kept/plan.aside-1.json", "/shared/kept/from-a-newer-version.json",
      "/shared/kept/plan.json.new", "/shared/new-folder/a", "/shared/Library/Caches/x",
      "/own/Documents/x", "/own/tmp/x", "/own/Library/Application Support/x",
    ] { disk.put("not json", at: path) }
    return disk
  }

  static func make(_ disk: PretendDisk) throws -> (DeleteEverything, PretendPhone) {
    let phone = PretendPhone(folders: folders, disk: disk)
    return (try #require(DeleteEverything(phone: phone, shared: shared, disk: disk)), phone)
  }

  @Test func everyPlaceHasAStep() {
    #expect(Set(Saved.Place.allCases.map(Erased.by)) == Set(Erased.allCases))
    #expect(Erased.allCases.first == .locks)
  }

  @Test func everythingGoes() async throws {
    let disk = Self.full()
    disk.put("apple's", at: "/shared/.com.apple.mobile_container_manager.metadata.plist")
    let (delete, phone) = try Self.make(disk)
    let result = await delete.start(at: Self.now)
    #expect(result.isDone && phone.now.left.isEmpty && !phone.now.isLocked)
    #expect(
      disk.files.keys.sorted() == ["/shared/.com.apple.mobile_container_manager.metadata.plist"])
    #expect(await delete.goOn(at: Self.now) == nil)
  }

  @Test func offlineItSaysWhatsLeftAndDoesItLater() async throws {
    let disk = Self.full()
    let (delete, phone) = try Self.make(disk)
    phone.change { $0.isOnline = false }
    let result = await delete.start(at: Self.now)
    #expect(result.left == [.box] && result.canStartAgain)
    // The keys to the box are all that stays, and the note.
    #expect(phone.now.boxKeys && !phone.now.isLocked)
    #expect(disk.files.keys.sorted() == ["/shared/erasing.json"])

    // Someone sets the app up again meanwhile. None of it goes.
    disk.put("{}", at: "/shared/kept/plan.json")
    phone.change { $0.isLocked = true }
    #expect(await delete.goOn(at: Self.now + 3600)?.left == [.box])
    phone.change { $0.isOnline = true }
    #expect(await delete.goOn(at: Self.now + 7200)?.isDone == true)
    #expect(phone.now.left.isEmpty && !phone.now.boxKeys && phone.now.isLocked)
    #expect(disk.files.keys.sorted() == ["/shared/kept/plan.json"])
  }

  /// They made a new box before the note was gone. Only a closing that was begun is finished.
  @Test func aNewBoxIsNeverClosed() async throws {
    let (delete, phone) = try Self.make(Self.full())
    phone.change { $0.isOnline = false }
    _ = await delete.start(at: Self.now)
    phone.change {
      $0.closing = false
      $0.boxKeys = true
      $0.isOnline = true
    }
    #expect(await delete.goOn(at: Self.now)?.isDone == true)
    #expect(phone.now.boxKeys)
  }

  @Test func aBoxTheServerErasedByItselfIsForgotten() async throws {
    let (delete, phone) = try Self.make(Self.full())
    phone.change { $0.isOnline = false }
    _ = await delete.start(at: Self.now)
    // A clock set back or a little forward changes nothing.
    #expect(await delete.goOn(at: Self.now - 86_400 * 400)?.left == [.box])
    #expect(await delete.goOn(at: Self.now + 86_400 * 97)?.left == [.box])
    #expect(await delete.goOn(at: Self.now + 86_400 * 99)?.isDone == true)
    #expect(!phone.now.boxKeys)
  }

  /// Wherever it dies, the next launch ends with nothing left and apps unlocked.
  @Test func dyingAnywhereIsFinishedAtTheNextLaunch() async throws {
    for steps in 0...12 {
      let disk = Self.full()
      let (delete, phone) = try Self.make(disk)
      phone.change { $0.dies = steps }
      _ = await delete.start(at: Self.now)
      phone.change { $0.dies = nil }
      _ = await delete.goOn(at: Self.now + 60)
      #expect(phone.now.left.isEmpty && !phone.now.isLocked, "after \(steps)")
      #expect(disk.files.isEmpty, "after \(steps)")
      #expect(await delete.goOn(at: Self.now + 120) == nil)
    }
  }

  @Test func aFullDiskStillDeletes() async throws {
    let disk = Self.full()
    disk.set(.full)
    let (delete, phone) = try Self.make(disk)
    #expect(await delete.start(at: Self.now).isDone)
    #expect(disk.files.isEmpty && !phone.now.isLocked)
  }

  @Test func whatsStuckIsTriedAgainAndNobodyStartsBefore() async throws {
    let disk = Self.full()
    let (delete, phone) = try Self.make(disk)
    phone.change { $0.stuck = [.files] }
    let result = await delete.start(at: Self.now)
    #expect(result.left == [.files] && !result.canStartAgain)
    phone.change { $0.stuck = [] }
    #expect(await delete.goOn(at: Self.now)?.isDone == true)
    #expect(disk.files.isEmpty)
  }

  @Test func aTimerThatLocksAgainMeanwhileIsUndone() async throws {
    let (delete, phone) = try Self.make(Self.full())
    phone.change { $0.locksAgain = true }
    #expect(await delete.start(at: Self.now).isDone)
    #expect(!phone.now.isLocked && phone.now.done.last == "openApps")
  }

  /// Without a note there's nothing to go on with, whatever a broken one says.
  @Test func nothingIsDeletedThatNobodyAskedFor() async throws {
    for note in [nil, "", "{\"schema\":1", "{\"schema\":9,\"value\":{}}"] {
      let disk = Self.full()
      try disk.remove(URL(filePath: "/shared/erasing.json"))
      if let note { disk.put(note, at: "/shared/erasing.json") }
      let before = disk.files
      let (delete, phone) = try Self.make(disk)
      #expect(await delete.goOn(at: Self.now) == nil)
      #expect(disk.files == before && phone.now.done.isEmpty)
    }
  }

  /// On a real disk, folders and all.
  @Test func realFoldersAreEmptied() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "erase-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    let folders = Folders(shared: root.appending(path: "shared"), own: root.appending(path: "own"))
    #expect(folders.prepare())
    for path in [
      "shared/kept/plan.json", "shared/phone-test/a/b", "shared/Library/Caches/x", "own/tmp/x",
    ] {
      let url = root.appending(path: path)
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try Data("x".utf8).write(to: url)
    }
    #expect(folders.erase())
    let left = try FileManager.default.subpathsOfDirectory(atPath: root.path).sorted()
    #expect(
      left == [
        "own", "own/tmp", "shared", "shared/Library", "shared/Library/Caches", "shared/kept",
      ])
  }
}
