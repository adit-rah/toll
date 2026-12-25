import Foundation

/// Clears what lies beside the app's files: a new one that was never finished, and what was kept aside,
/// once a version that could read it has had its time. The lock clears its own.
public struct Leftovers: Job {
  public let name = "leftovers"
  private let folders: Folders
  private let disk: any Disk

  public init(folders: Folders, disk: any Disk = PhoneDisk()) {
    self.folders = folders
    self.disk = disk
  }

  public func next(at time: JobTime) -> Went {
    var isStuck = false
    for place in [Saved.Place.shared, .kept] {
      guard let folder = folders.folder(for: place) else { continue }
      for name in (disk.names(in: folder) ?? []).sorted() {
        let file = folder.appendingPathComponent(name)
        guard let lasts = Self.lasts(name, in: place), let since = disk.changed(file),
          time.now.timeIntervalSince(since) > lasts
        else { continue }
        if (try? disk.remove(file)) != nil { return .more }
        isStuck = true
      }
    }
    return isStuck ? .notNow : .done
  }

  /// Nil for a file itself, and for everything of the lock's.
  private static func lasts(_ name: String, in place: Saved.Place) -> TimeInterval? {
    guard let saved = Saved.owner(ofFileNamed: name, in: place), saved.age == .now,
      saved.file.writer != .lock, case .exact(let exact) = saved.name
    else { return nil }
    if name == Aside.new(exact) { return Numbers.halfWrittenLasts }
    return name == exact ? nil : Numbers.asideLasts
  }
}
