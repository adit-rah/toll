import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles

struct DeleteTests {
  static let shared = URL(filePath: "/shared")
  static let folders = Folders(shared: shared, own: URL(filePath: "/own"))
  static let now = Date(timeIntervalSince1970: 1_800_000_000)

  static let ready = "/shared/erasing-ready.json"

  /// One file for every file on the list, and what isn't on it. The app was opened before, so the note
  /// for deleting is ready.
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
      "/own/Library/Caches/x", "/own/Library/SplashBoard/Snapshots/last.ktx",
    ] { disk.put("not json", at: path) }
    disk.put(
      #"{"schema":1,"value":{"left":[\#(Erased.allCases.map { "\"\($0)\"" }.joined(separator: ","))]}}"#,
      at: ready)
    try? disk.remove(URL(filePath: "/shared/erasing.json"))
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
    let apples = [
      "/own/Library/Caches/com.apple.metal/x", "/own/Library/Preferences/com.advan.toll.plist",
      "/shared/.com.apple.mobile_container_manager.metadata.plist",
    ]
    for path in apples { disk.put("apple's", at: path) }
    let (delete, phone) = try Self.make(disk)
    let result = await delete.start(at: Self.now)
    #expect(result.isDone && phone.now.left.isEmpty && !phone.now.isLocked)
    #expect(disk.files.keys.sorted() == apples)
    #expect(await delete.goOn(at: Self.now) == nil)
  }

  @Test func offlineItSaysWhatsLeftAndDoesItLater() async throws {
    let disk = Self.full()
    let (delete, phone) = try Self.make(disk)
    phone.change { $0.isOnline = false }
    let result = await delete.start(at: Self.now)
    #expect(result.left == [.box] && result.canStartAgain && !result.isDone)
    #expect(result.stays.map(\.file.id).contains("post.keys."))
    // What the box needs is all that stays, and the note.
    #expect(phone.now.boxKeys && phone.now.ownKey && !phone.now.isLocked)
    #expect(disk.files.keys.sorted() == ["/shared/erasing.json"])

    // Someone sets the app up again meanwhile. None of it goes.
    disk.put("{}", at: "/shared/kept/plan.json")
    phone.change { $0.isLocked = true }
    #expect(await delete.goOn(at: Self.now + 3600)?.left == [.box])
    phone.change { $0.isOnline = true }
    #expect(await delete.goOn(at: Self.now + 7200)?.isDone == true)
    #expect(phone.now.left.isEmpty && !phone.now.boxKeys && phone.now.isLocked)
    #expect(disk.files.keys.sorted() == [Self.ready, "/shared/kept/plan.json"])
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

  /// Another iPhone may have opened the box all along, so no wait is long enough to stop asking.
  @Test(arguments: [true, false])
  func itAsksUntilTheServerAnswers(isElsewhere: Bool) async throws {
    let (delete, phone) = try Self.make(Self.full())
    phone.change {
      $0.isOnline = false
      $0.isElsewhere = isElsewhere
    }
    _ = await delete.start(at: Self.now)
    for days in [-400.0, 97, 99, 4000] {
      #expect(await delete.goOn(at: Self.now + 86_400 * days)?.left == [.box])
    }
    #expect(phone.now.boxKeys && phone.now.ownKey)
    phone.change { $0.isOnline = true }
    #expect(await delete.goOn(at: Self.now + 86_400 * 4001)?.isDone == true)
    #expect(phone.now.boxKeys == isElsewhere && !phone.now.ownKey)
  }

  /// Whether the box is closed or another iPhone has it, nothing is left to do here.
  @Test func aBoxOnAnotherPhoneIsNothingToWaitFor() async throws {
    let disk = Self.full()
    let (delete, phone) = try Self.make(disk)
    phone.change { $0.isElsewhere = true }
    let result = await delete.start(at: Self.now)
    #expect(result.isDone && result.stays.isEmpty && disk.files.isEmpty)
    #expect(phone.now.boxKeys && !phone.now.ownKey)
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
    #expect(!phone.now.isLocked && phone.now.done.contains("lookAgain"))
  }

  @Test func itIsntDoneWhileAppsAreShut() async throws {
    let (delete, phone) = try Self.make(Self.full())
    phone.change { $0.neverOpens = true }
    let result = await delete.start(at: Self.now)
    #expect(result.left == [.locks] && !result.canStartAgain)
    phone.change { $0.neverOpens = false }
    #expect(await delete.goOn(at: Self.now)?.isDone == true)
  }

  /// Any one thing that can't be removed, wherever it is.
  @Test func itIsntDoneWhileAFileIsLeft() async throws {
    for path in Self.full().files.keys where path != Self.ready {
      let disk = Self.full()
      disk.stick(Set(Self.parents(of: path)))
      let (delete, _) = try Self.make(disk)
      let result = await delete.start(at: Self.now)
      #expect(result.left == [.files] && !result.canStartAgain, "\(path)")
    }
  }

  /// Everything's gone and the note still says to erase it, so whatever came next would go too.
  @Test func itIsntDoneWhileItsNoteIsThere() async throws {
    let disk = Self.full()
    disk.stick(["/shared/erasing.json"])
    let (delete, _) = try Self.make(disk)
    let result = await delete.start(at: Self.now)
    #expect(!result.isDone && !result.canStartAgain)
  }

  private static func parents(of path: String) -> [String] {
    let parts = path.split(separator: "/")
    return parts.indices.map { "/" + parts[...$0].joined(separator: "/") }
  }

  /// The note can't be opened, so nobody knows what's left. Whatever was written could be erased.
  @Test func nobodyStartsWhileTheNoteIsShut() async throws {
    let disk = Self.full()
    disk.put("{}", at: "/shared/erasing.json")
    disk.lock(true)
    let (delete, phone) = try Self.make(disk)
    #expect(await delete.goOn(at: Self.now)?.canStartAgain == false)
    #expect(phone.now.done.isEmpty)
  }

  @Test func theNoteIsReadyAfterTheFirstLaunch() async throws {
    let disk = PretendDisk()
    let (delete, _) = try Self.make(disk)
    #expect(await delete.goOn(at: Self.now) == nil)
    #expect(
      disk.files
        == Self.full().files.filter { $0.key == Self.ready }.mapValues { old in
          var new = old
          new.opens = .always
          new.inBackup = false
          return new
        })
  }

  /// Nothing was ready, and the disk is full until the files are gone.
  @Test func roomThatErasingMakesIsUsedForTheNote() async throws {
    let disk = Self.full()
    try disk.remove(URL(filePath: Self.ready))
    let phone = PretendPhone(folders: Self.folders, disk: disk)
    // It dies right after the files.
    let dying = BusyPhone(phone: phone) { what in
      if what == .files { disk.set(.none) }
      if what == .choices {
        disk.stop()
        phone.change { $0.dies = 0 }
      }
    }
    disk.set(.full)
    let delete = try #require(DeleteEverything(phone: dying, shared: Self.shared, disk: disk))
    _ = await delete.start(at: Self.now)
    disk.set(.none)
    #expect(disk.files.keys.sorted() == ["/shared/erasing.json"])
    phone.change { $0.dies = nil }
    let next = try #require(
      DeleteEverything(phone: phone, shared: Self.shared, disk: disk))
    #expect(await next.goOn(at: Self.now)?.isDone == true)
    #expect(phone.now.left.isEmpty && disk.files.isEmpty)
  }

  @Test func aNoteFromANewerVersionIsntInTheWay() async throws {
    let disk = Self.full()
    try disk.remove(URL(filePath: Self.ready))
    disk.put("{\"schema\":9,\"value\":{}}", at: "/shared/erasing.json")
    let (delete, phone) = try Self.make(disk)
    phone.change { $0.isOnline = false }
    let result = await delete.start(at: Self.now)
    #expect(result.left == [.box] && result.canStartAgain)
    #expect(await delete.goOn(at: Self.now)?.left == [.box])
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
