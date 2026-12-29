import Foundation
import LockRules

/// The lock's place in the folder the app shares with its extensions. It stays out of every backup: a
/// lock from one phone means nothing on another.
struct SharedFolder: LockDisk {
  let shared: URL
  private var folder: URL { shared.appending(path: "kept", directoryHint: .isDirectory) }

  init(at shared: URL) { self.shared = shared }

  /// Nil when iPhone doesn't give the folder. Then nothing can be locked, or known about a lock.
  init?() {
    #if canImport(Darwin)
      let named = Bundle.main.object(forInfoDictionaryKey: "TollAppGroup") as? String
      var shared = FileManager.default.containerURL(
        forSecurityApplicationGroupIdentifier: named ?? "group.com.advan.toll")
      // The same stand-in as the app's other files use, on a simulator only.
      #if targetEnvironment(simulator)
        shared = shared ?? URL.applicationSupportDirectory.appending(path: "simulator-group")
      #endif
      guard let shared else { return nil }
      self.shared = shared
    #else
      return nil
    #endif
  }

  func look(at name: String) -> OnDisk {
    do { return .data(try Data(contentsOf: url(name))) } catch {
      // Only a plain "there's no such file" counts. After any other failure there may be one.
      let code = (error as? CocoaError)?.code
      return code == .fileReadNoSuchFile || code == .fileNoSuchFile ? .nothing : .shut
    }
  }

  /// Open to the lock even before the phone is first unlocked after a restart.
  func put(_ data: Data, at name: String) -> Bool {
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      #if os(iOS)
        try data.write(to: url(name), options: [.atomic, .noFileProtection])
      #else
        try data.write(to: url(name), options: .atomic)
      #endif
      #if canImport(Darwin)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var (file, folder) = (url(name), folder)
        try? file.setResourceValues(values)
        try? folder.setResourceValues(values)
      #endif
      return true
    } catch { return false }
  }

  func remove(_ name: String) { try? FileManager.default.removeItem(at: url(name)) }

  func move(_ name: String, to other: String) -> Bool {
    remove(other)
    return (try? FileManager.default.moveItem(at: url(name), to: url(other))) != nil
  }

  func hasEarlierLock() -> Bool {
    FileManager.default.fileExists(atPath: shared.appending(path: "state.json").path)
  }

  /// Runs `body` while no other program is looking at the lock. If iPhone won't arrange that, or the other
  /// one is stuck, it runs all the same: a wake that does nothing is worse than two at once. The one that
  /// was stuck then changes nothing more (`LockTurn`).
  func alone(_ body: () -> Void) {
    #if canImport(Darwin)
      var ran = false
      let coordinator = NSFileCoordinator(filePresenter: nil)
      // Apple lets any thread do this, and it ends only the waiting.
      nonisolated(unsafe) let waiting = coordinator
      let isLongEnough = DispatchWorkItem { waiting.cancel() }
      DispatchQueue.global(qos: .userInitiated)
        .asyncAfter(deadline: .now() + LockNumbers.turn, execute: isLongEnough)
      coordinator.coordinate(writingItemAt: url(LockFiles.book), options: [], error: nil) { _ in
        isLongEnough.cancel()
        ran = true
        body()
      }
      isLongEnough.cancel()
      if ran { return }
    #endif
    body()
  }

  private func url(_ name: String) -> URL { folder.appending(path: name) }
}
