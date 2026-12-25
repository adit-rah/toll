import EarlierFiles
import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles

/// Ways to lose something, leave it behind or write it unseen. Each of these happened once.
struct BreakerTests {
  // MARK: The list

  /// The same as what the list check catches, written another way.
  @Test(arguments: [
    "UserDefaults.standard.set(\n  value,\n  forKey: \"new\")",
    "UserDefaults.standard.setValue(1, forKey: \"new\")",
    "let disk = PhoneDisk()\ntry disk.put(data, at: url, opens: .always, inBackup: true)",
    "TransitionLog(url: folder.appending(path: name)).append(line)",
    "Keychain().set(\"x\", account: \"new\", in: .thisPhone)",
    "try KeychainSafe(group: nil, synced: true).write(data, to: \"new\")",
    "let file = open(path, O_CREAT | O_WRONLY)\n_ = Darwin.write(file, bytes, count)",
    "let name = \"diary\" + \".json\"",
  ])
  func aWriteInOtherWordsFails(_ line: String) throws {
    var audit = Audit(sources: try Scan.everything(in: Scan.ios))
    audit.sources.append(try Scan.source("Packages/New/Sources/New/A.swift", line + "\n"))
    #expect(!audit.faults().isEmpty)
  }

  /// The file is known and makes as many writes as before, to something new.
  @Test(arguments: [
    (
      "Packages/TollData/Sources/TollData/Location/LocationAccess.swift",
      ".set(true, forKey: \"askedAlways\")", ".set(true, forKey: \"asleepAt\")"
    ),
    (
      "Packages/SavedFiles/Sources/SavedFilesDevice/Keychain.swift",
      "SecItemAdd(new as CFDictionary, nil)", "SecItemAdd(other(\"asleepAt\"), nil)"
    ),
  ])
  func anotherNameInAKnownFileFails(_ path: String, _ old: String, _ new: String) throws {
    var audit = Audit(sources: try Scan.everything(in: Scan.ios))
    let index = try #require(audit.sources.firstIndex { $0.path == path })
    let code = audit.sources[index].code
    try #require(code.contains(old))
    audit.sources[index] = try Scan.source(path, code.replacingOccurrences(of: old, with: new))
    #expect(!audit.faults().isEmpty)
  }

  /// What the post office keeps in the Keychain. Without the keys and the mark that it's off, a box
  /// that couldn't be closed offline never is.
  @Test(arguments: ["post.keys.1", "post.off.1", "post.friend.1.a", "post.link.1.a"])
  func whatFriendsNeedIsOnTheList(_ name: String) {
    let kept = Saved.all.filter { $0.place == .iCloudKeychain || $0.place == .keychain }
    #expect(kept.contains { $0.name.covers(name) })
  }

  // MARK: The earlier app

  /// Its file is gone and the rest is there. Apps may still be shut, and "never here" leaves them so.
  @Test func aLostFileIsntNeverHere() {
    let disk = PretendDisk()
    disk.put(EarlierFolderTests.night, at: "/shared/nights.jsonl")
    disk.put("{}", at: "/shared/windows.json")
    let found = EarlierFolder(shared: D.shared, disk: disk).read(
      copies: [], in: EarlierFolderTests.calendar)
    #expect(found != .nothing)
  }

  // MARK: Delete everything

  typealias D = DeleteTests

  /// The note says "everything" until it's written again. If that one write fails, the next start
  /// erases what someone set up since.
  @Test(arguments: [true, false])
  func aNewStartIsNeverErased(isOnline: Bool) async throws {
    for step in 1...200 {
      let disk = D.full()
      let (delete, phone) = try D.make(disk)
      phone.change { $0.isOnline = isOnline }
      disk.set(.failsAt(step))
      guard await delete.start(at: D.now).canStartAgain else { continue }
      disk.set(.none)
      disk.put("new", at: "/shared/kept/plan.json")
      _ = await delete.goOn(at: D.now + 3600)
      #expect(disk.files["/shared/kept/plan.json"] != nil, "step \(step) failed")
    }
  }

  @Test func aFullDiskOfflineStillClosesTheBoxLater() async throws {
    let disk = D.full()
    let (delete, phone) = try D.make(disk)
    phone.change { $0.isOnline = false }
    disk.set(.full)
    #expect(await delete.start(at: D.now).left == [.box])
    disk.set(.none)
    phone.change { $0.isOnline = true }
    _ = await delete.goOn(at: D.now + 3600)
    #expect(!phone.now.boxKeys)
  }

  @Test func dyingOnAFullDiskIsFinishedAtTheNextLaunch() async throws {
    let disk = D.full()
    let (delete, phone) = try D.make(disk)
    disk.set(.full)
    phone.change { $0.dies = 3 }
    _ = await delete.start(at: D.now)
    disk.set(.none)
    phone.change { $0.dies = nil }
    _ = await delete.goOn(at: D.now + 60)
    #expect(phone.now.left.isEmpty && disk.files.isEmpty)
  }

  /// The lock's timer goes off just after the files went, and the lock writes its file again.
  @Test func aFileWrittenMeanwhileGoesToo() async throws {
    let disk = D.full()
    let phone = WakingPhone(phone: PretendPhone(folders: D.folders, disk: disk), disk: disk)
    let delete = try #require(DeleteEverything(phone: phone, shared: D.shared, disk: disk))
    #expect(await delete.start(at: D.now).isDone)
    #expect(disk.files.isEmpty)
  }

  /// iPhone's pictures of the last screens, and anything else under the app's `Library`.
  @Test func picturesOfTheScreensGoToo() {
    let disk = PretendDisk()
    disk.put("picture", at: "/own/Library/SplashBoard/Snapshots/last.ktx")
    let isDone = D.folders.erase(disk: disk)
    #expect(!isDone || disk.files.isEmpty)
  }

  private struct WakingPhone: ErasingPhone {
    let phone: PretendPhone
    let disk: PretendDisk

    func erase(_ what: Erased, keepingBox: Bool) async -> Bool {
      let isGone = await phone.erase(what, keepingBox: keepingBox)
      if what == .files { disk.put("{}", at: "/shared/kept/lock.json") }
      return isGone
    }
    func lookAgain(keepingBox: Bool) async -> Set<Erased> {
      await phone.lookAgain(keepingBox: keepingBox)
    }
    func closeBox() async -> Bool { await phone.closeBox() }
    func finishClosingBox() async -> Bool { await phone.finishClosingBox() }
    func forgetClosingBox() async -> Bool { await phone.forgetClosingBox() }
  }
}
