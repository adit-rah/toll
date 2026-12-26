import Foundation

/// The few things done to a disk, so a test can fail or stop at each one.
public protocol Disk: Sendable {
  func look(at url: URL) -> OnDisk
  /// Writes a whole new file and waits until it's really there.
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws
  /// Adds to the end of a file, which is made if it isn't there. It doesn't wait until it's really there,
  /// and stopped half-way it leaves a part of it.
  func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws
  /// Puts one file in the place of another in one step.
  func move(_ url: URL, over other: URL) throws
  /// A second copy. It never replaces a file.
  func copy(_ url: URL, to other: URL) throws
  /// When a file was last written, or put beside another by `copy`. Nil when it can't be told.
  func changed(_ url: URL) -> Date?
  /// Something that's already gone is fine.
  func remove(_ url: URL) throws
  /// Everything in a folder. Empty when there's no folder, and nil when it can't be told.
  func names(in folder: URL) -> [String]?
  /// Every later copy of the phone leaves it out: a file, or a folder and whatever comes into it.
  func keepOutOfBackup(_ url: URL) throws
  func make(folder: URL) throws
  /// Runs `body` while no other program changes the file. False when it couldn't, and then nothing ran.
  func hold(_ url: URL, _ body: () -> Void) -> Bool
}

extension Disk {
  /// For a disk in a test. A real one, and one around another, does better.
  public func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    switch look(at: url) {
    case .nothing: try put(data, at: url, opens: opens, inBackup: false)
    case .data(let before): try put(before + data, at: url, opens: opens, inBackup: false)
    case .shut: throw CocoaError(.fileReadNoPermission)
    }
  }
}

public enum OnDisk: Sendable, Equatable {
  case nothing
  case data(Data)
  /// It's there and can't be opened now, such as before the phone is first unlocked.
  case shut
}

/// The phone's own disk.
public struct PhoneDisk: Disk {
  public init() {}

  public func look(at url: URL) -> OnDisk {
    do {
      return .data(try Data(contentsOf: url))
    } catch {
      return Self.isMissing(error) ? .nothing : .shut
    }
  }

  /// Only a plain "there's no such file" counts. Any other failure means there may be one.
  static func isMissing(_ error: any Error) -> Bool {
    let code = (error as? CocoaError)?.code
    return code == .fileReadNoSuchFile || code == .fileNoSuchFile
  }

  public func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    // A half-written one from before may have been made to open less often.
    try remove(url)
    #if os(iOS)
      let options: Data.WritingOptions =
        switch opens {
        case .always: .noFileProtection
        case .afterFirstUnlock: .completeFileProtectionUntilFirstUserAuthentication
        case .unlocked: .completeFileProtectionUnlessOpen
        }
      try data.write(to: url, options: options)
    #else
      try data.write(to: url)
    #endif
    if !inBackup { try keepOutOfBackup(url) }
    let file = try FileHandle(forUpdating: url)
    defer { try? file.close() }
    #if canImport(Darwin)
      // The new file has to be there before its name is, whatever order the disk likes.
      if fcntl(file.fileDescriptor, F_BARRIERFSYNC) == 0 { return }
    #endif
    try file.synchronize()
  }

  public func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    let file: FileHandle
    do { file = try FileHandle(forWritingTo: url) } catch {
      guard Self.isMissing(error) else { throw error }
      return try put(data, at: url, opens: opens, inBackup: false)
    }
    defer { try? file.close() }
    try file.seekToEnd()
    try file.write(contentsOf: data)
  }

  public func move(_ url: URL, over other: URL) throws {
    guard rename(url.path, other.path) == 0 else {
      throw CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: other.path])
    }
  }

  public func copy(_ url: URL, to other: URL) throws {
    // A second name needs no room, so it can be made on a full disk.
    do { try FileManager.default.linkItem(at: url, to: other) } catch {
      try FileManager.default.copyItem(at: url, to: other)
    }
    // From now on, and not from when it was first written.
    utimes(other.path, nil)
  }

  public func changed(_ url: URL) -> Date? {
    let about = try? FileManager.default.attributesOfItem(atPath: url.path)
    return about?[.modificationDate] as? Date
  }

  public func remove(_ url: URL) throws {
    do { try FileManager.default.removeItem(at: url) } catch let error {
      guard Self.isMissing(error) else { throw error }
    }
  }

  public func names(in folder: URL) -> [String]? {
    do { return try FileManager.default.contentsOfDirectory(atPath: folder.path) } catch {
      return Self.isMissing(error) ? [] : nil
    }
  }

  public func keepOutOfBackup(_ url: URL) throws {
    #if canImport(Darwin)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      var marked = url
      marked.removeAllCachedResourceValues()
      try marked.setResourceValues(values)
    #endif
  }

  public func make(folder: URL) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  public func hold(_ url: URL, _ body: () -> Void) -> Bool {
    #if canImport(Darwin)
      var ran = false
      var error: NSError?
      NSFileCoordinator(filePresenter: nil).coordinate(
        writingItemAt: url, options: [], error: &error
      ) { _ in
        ran = true
        body()
      }
      return ran
    #else
      let folder = url.deletingLastPathComponent()
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let file = open(folder.path, O_RDONLY)
      guard file >= 0, flock(file, LOCK_EX) == 0 else { return false }
      defer { close(file) }
      body()
      return true
    #endif
  }
}
