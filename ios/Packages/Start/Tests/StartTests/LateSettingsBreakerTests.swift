import Foundation
import Keeping
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start
@testable import StartDevice

/// A disk that has read one file and is slow to hand it over, once.
private final class SlowToHand: Disk {
  private let disk = PhoneDisk()
  private let name: String
  let isReading = Mutex(false)
  let isHeld = Mutex(true)
  init(_ name: String) { self.name = name }

  func look(at url: URL) -> OnDisk {
    let found = disk.look(at: url)
    guard url.lastPathComponent == name, isHeld.withLock({ $0 }) else { return found }
    isReading.withLock { $0 = true }
    while isHeld.withLock({ $0 }) { Thread.sleep(forTimeInterval: 0.005) }
    return found
  }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try disk.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    try disk.extend(url, by: data, opens: opens)
  }
  func move(_ url: URL, over other: URL) throws { try disk.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try disk.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { disk.changed(url) }
  func remove(_ url: URL) throws { try disk.remove(url) }
  func names(in folder: URL) -> [String]? { disk.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws { try disk.keepOutOfBackup(url) }
  func make(folder: URL) throws { try disk.make(folder: folder) }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { disk.hold(url, body) }
}

/// "Just the lock" is written beside the settings in one file, and nobody waits for that any more.
@Suite(.serialized) struct LateSettingsBreakerTests {
  private func copy(_ unlocks: Int) -> SettingsCopy {
    let hours = UsualHours(every: .init(lock: TimeOfDay(22, 0), unlock: TimeOfDay(6, 0)))
    return SettingsCopy(
      usual: hours, rules: NightRules(unlocksAWeek: unlocks), daytime: [], phone: "this")
  }

  /// The file is slower than "Delete everything" waits. What it held before mustn't come back: a lock
  /// that's new begins from it.
  @Test func aLateChoiceWritesNothingAfterADeletion() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("settings.json")
    #expect(try #require(SettingsFile(shared: folder)).keep(copy(5)))

    let disk = SlowToHand("settings.json")
    let gates = Gates(disk: disk) { false }
    let behind = Behind()
    let files = BehindFiles(gates.files, behind) { gates.now.waiting.door }
    let done = Mutex(false)
    Thread.detachNewThread {
      SettingsFile(shared: folder, files: files)?.keep(justTheLock: true)
      done.withLock { $0 = true }
    }
    for _ in 0..<1000 where !disk.isReading.withLock({ $0 }) {
      try await Task.sleep(for: .milliseconds(5))
    }
    gates.shut()
    _ = await gates.deleting {
      try? FileManager.default.removeItem(at: url)
      return EraseResult(left: [], isNoteSafe: true)
    }
    #expect(gates.now.isOpen)
    disk.isHeld.withLock { $0 = false }
    for _ in 0..<1000 where !done.withLock({ $0 }) {
      try await Task.sleep(for: .milliseconds(5))
    }
    await behind.settled()
    #expect(SettingsFile(shared: folder)?.read() == nil, "the settings are back")
  }
}
