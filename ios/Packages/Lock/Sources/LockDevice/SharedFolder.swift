import Foundation

#if canImport(Darwin)
  import Darwin
#else
  import Glibc
#endif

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

  /// Every write makes a new file, so its number and its time are new.
  func stamp(of name: String) -> Stamp {
    var file = stat()
    guard stat(url(name).path, &file) == 0 else { return .none }
    #if canImport(Darwin)
      let time = file.st_mtimespec
    #else
      let time = file.st_mtim
    #endif
    return .file([Int(file.st_ino), Int(time.tv_sec), Int(time.tv_nsec), Int(file.st_size)])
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

  /// Runs `body` while no other program is at the lock's files. It may only read and write them: whoever
  /// asks iPhone something in here holds up every other program for as long as that takes. If iPhone won't
  /// arrange it, it runs all the same: a wake that does nothing is worse than two at once.
  func alone(_ body: () -> Void) {
    #if canImport(Darwin)
      var ran = false
      NSFileCoordinator(filePresenter: nil)
        .coordinate(writingItemAt: url(LockFiles.book), options: [], error: nil) { _ in
          ran = true
          body()
        }
      if ran { return }
    #endif
    body()
  }

  private func url(_ name: String) -> URL { folder.appending(path: name) }
}
