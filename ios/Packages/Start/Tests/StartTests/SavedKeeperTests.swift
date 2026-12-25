import Foundation
import Promises
import SavedFiles
import StartKeepers
import Synchronization
import Testing

@MainActor struct SavedKeeperTests {
  @Test func aListThatCantBeReadYetKeepsWhatItHad() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let disk = ShutDisk()
    let context = PartContext(kept: folder, disk: disk)
    let first = KeptTimesKeeper(context)
    first.carryOut(try OwnCommand("keptTimes", "coffee"))
    first.carryOut(try OwnCommand("keptTimes", "lights"))

    disk.shut.withLock { $0 = true }
    let later = KeptTimesKeeper(context)
    let answer = try OwnCommand("keptTimes", "tasks")
    later.carryOut(answer)
    #expect(shown(later) == ["tasks"])

    disk.shut.withLock { $0 = false }
    #expect(shown(later) == ["coffee", "lights", "tasks"])
    #expect(shown(KeptTimesKeeper(context)) == ["coffee", "lights", "tasks"])
  }

  private func shown(_ keeper: KeptTimesKeeper) -> [String]? {
    var own = OwnState()
    keeper.write(into: &own)
    return own[OwnKey<[String]>("keptTimes")]
  }
}

/// The phone's disk, which can stop opening what's on it.
private final class ShutDisk: Disk {
  let shut = Mutex(false)
  private let phone = PhoneDisk()

  func look(at url: URL) -> OnDisk { shut.withLock { $0 } ? .shut : phone.look(at: url) }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try phone.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func move(_ url: URL, over other: URL) throws { try phone.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try phone.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { phone.changed(url) }
  func remove(_ url: URL) throws { try phone.remove(url) }
  func names(in folder: URL) -> [String]? { phone.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws { try phone.keepOutOfBackup(url) }
  func make(folder: URL) throws { try phone.make(folder: folder) }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { phone.hold(url, body) }
}
