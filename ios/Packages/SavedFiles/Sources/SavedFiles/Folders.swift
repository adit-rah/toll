import Foundation

/// Where files go.
public struct Folders: Sendable {
  static let keptName = "kept"

  /// What the app shares with its extensions.
  public let shared: URL
  /// The app's own `Library`, `Documents` and `tmp`, or nil in an extension.
  public let own: URL?
  /// Stays out of every backup. Whatever is written here is covered, even by code that marks nothing.
  public var kept: URL { shared.appendingPathComponent(Self.keptName, isDirectory: true) }

  public init(shared: URL, own: URL? = nil) {
    self.shared = shared
    self.own = own
  }

  public func folder(for place: Saved.Place) -> URL? {
    switch place {
    case .shared: shared
    case .kept: kept
    case .own: own?.appendingPathComponent("Library/Application Support", isDirectory: true)
    default: nil
    }
  }

  /// Makes the kept folder and marks it, and marks the earlier files about health again. Every launch
  /// does it first: a mark can be lost, and a new file has to find the folder marked. False when the
  /// folder isn't there or isn't marked, and then nothing about health may be written.
  public func prepare() -> Bool {
    do {
      try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
      for saved in Saved.all where saved.file.aboutHealth && saved.age != .now {
        if let folder = folder(for: saved.place), let name = saved.name.text {
          try? Self.keepOutOfBackup(folder.appendingPathComponent(name))
        }
      }
      try Self.keepOutOfBackup(kept)
      return true
    } catch {
      return false
    }
  }

  static func keepOutOfBackup(_ url: URL) throws {
    #if canImport(Darwin)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      var marked = url
      marked.removeAllCachedResourceValues()
      try marked.setResourceValues(values)
    #endif
  }

  /// Once its times and apps are safe in the new files, the earlier app's own file has no reason to be
  /// in a backup: on another iPhone it would bring a night back that's long over. It isn't changed.
  public func retireEarlierFiles(disk: any Disk = PhoneDisk()) {
    for name in disk.names(in: shared) ?? [] {
      guard let saved = Saved.owner(ofFileNamed: name, in: .shared), saved.age != .now else {
        continue
      }
      try? Self.keepOutOfBackup(shared.appendingPathComponent(name))
    }
  }

  /// Empties every folder, and makes the kept one again so that whatever is written next is covered.
  /// The note that deleting isn't over stays until it is.
  public func erase(disk: any Disk = PhoneDisk()) -> Bool {
    let sweep = Sweep(disk: disk)
    let note = Saved.erasing.file.id
    var all = [
      sweep.empty(shared, keeping: ["Library", note]),
      sweep.empty(shared.appendingPathComponent("Library"), keeping: Self.apples),
    ]
    all += ["Application Support", "Caches"].map {
      sweep.empty(shared.appendingPathComponent("Library/\($0)"))
    }
    if let own {
      all += ["Documents", "tmp", "Library/Application Support", "Library/Caches"].map {
        sweep.empty(own.appendingPathComponent($0))
      }
    }
    _ = prepare()
    return all.allSatisfy(\.self)
  }

  /// Folders iPhone makes in `Library`. The first two are emptied, and the settings are erased as
  /// settings.
  private static let apples: Set<String> = ["Application Support", "Caches", "Preferences"]
}
