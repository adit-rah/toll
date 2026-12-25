import Foundation
import Promises
import SetupPages
import StartKeepers
import Testing

/// What someone who has just installed the app is shown, with the lock and setup on real folders.
@MainActor struct FreshInstallTests {
  private static let now = Date(timeIntervalSince1970: 1_798_218_000)
  private let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  private func opened(on shared: URL) async -> (LockStatus, [PageID]) {
    let lock = MadeLock(.current, in: shared)
    await lock.look(at: Self.now)
    var own = OwnState()
    SetupKeeper(kept: shared.appending(path: "kept")).write(into: &own)
    let status = lock.status(at: Self.now)
    let snapshot = Snapshot(
      now: Self.now, calendar: .current, lock: status, usual: lock.usual(), sky: .toronto, own: own)
    return (status, Setup.unfinished(snapshot))
  }

  @Test(arguments: [false, true])
  func nothingSavedOpensSetup(folderIsThere: Bool) async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    if folderIsThere {
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }
    let (status, pages) = await opened(on: root)
    #expect(status.state == .notSetUp(.apps))
    #expect(pages == [.setup])
  }

  @Test func aFolderThatCannotBeOpenedSaysSo() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    // A file stands where the folder would be, so nothing under it can be looked at.
    try Data().write(to: root)
    let (status, _) = await opened(on: root)
    guard case .broken = status.state else {
      Issue.record("read as \(status.state)")
      return
    }
  }
}
