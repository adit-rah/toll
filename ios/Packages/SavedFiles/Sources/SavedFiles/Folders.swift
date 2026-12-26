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
    case .caches: own?.appendingPathComponent("Library/Caches", isDirectory: true)
    default: nil
    }
  }

  /// Makes the kept folder and marks it, and marks every file the earlier app left: on another iPhone
  /// those would bring back a night that's long over, or sleep from Apple Health. Every launch does it
  /// first, because a mark can be lost. False when the folder isn't there or isn't marked, and then
  /// nothing about health may be written.
  public func prepare(disk: any Disk = PhoneDisk()) -> Bool {
    for place in [Saved.Place.shared, .own] {
      guard let folder = folder(for: place) else { continue }
      for name in disk.names(in: folder) ?? [] {
        guard let saved = Saved.owner(ofFileNamed: name, in: place), saved.age != .now else {
          continue
        }
        try? disk.keepOutOfBackup(folder.appendingPathComponent(name))
      }
    }
    do {
      try disk.make(folder: kept)
      try disk.keepOutOfBackup(kept)
      return true
    } catch {
      return false
    }
  }

  /// For "Try again": files that stopped the app are read once more.
  public func tryAgain(disk: any Disk = PhoneDisk()) {
    for place in [Saved.Place.shared, .kept] {
      guard let folder = folder(for: place) else { continue }
      for name in disk.names(in: folder) ?? [] where name.hasSuffix(Aside.trying("")) {
        guard Saved.owner(ofFileNamed: name, in: place)?.age == .now else { continue }
        try? disk.remove(folder.appendingPathComponent(name))
      }
    }
  }

  /// Empties every folder, and makes the kept one again so that whatever is written next is covered.
  /// The note that deleting isn't over stays until it is. True when nothing is left.
  public func erase(disk: any Disk = PhoneDisk()) -> Bool {
    let sweep = Sweep(disk: disk)
    var isEmpty = sweep.empty(shared, keeping: ["Library", Saved.erasing.file.id])
    for library in [shared, own].compactMap({ $0?.appendingPathComponent("Library") }) {
      // iPhone's pictures of the last screens are in here too.
      isEmpty = sweep.empty(library, keeping: Self.apples) && isEmpty
      for folder in ["Application Support", "Caches"] {
        isEmpty = sweep.empty(library.appendingPathComponent(folder)) && isEmpty
      }
    }
    for folder in ["Documents", "tmp"] {
      guard let own else { break }
      isEmpty = sweep.empty(own.appendingPathComponent(folder)) && isEmpty
    }
    _ = prepare(disk: disk)
    return isEmpty
  }

  /// Folders iPhone makes in `Library`. The first two are emptied, and the settings are erased as
  /// settings.
  private static let apples: Set<String> = ["Application Support", "Caches", "Preferences"]
}

/// Empties a folder, whatever is in it: a file nobody can read, one from a newer version, one that
/// isn't on the list.
public struct Sweep: Sendable {
  private let disk: any Disk

  public init(disk: any Disk = PhoneDisk()) { self.disk = disk }

  /// What iPhone keeps in the app's folders for itself.
  static func isApples(_ name: String) -> Bool {
    name.hasPrefix(".com.apple.") || name.hasPrefix("com.apple.")
  }

  /// `keeping` are folders swept on their own, and the note that says deleting isn't over. True when
  /// nothing else is left.
  public func empty(_ folder: URL, keeping: Set<String> = []) -> Bool {
    func ours() -> [String]? {
      disk.names(in: folder)?.filter { !keeping.contains($0) && !Self.isApples($0) }
    }
    for name in ours() ?? [] { try? disk.remove(folder.appendingPathComponent(name)) }
    return ours()?.isEmpty == true
  }

  /// Files that aren't on the list, for a test build to complain about.
  public func strangers(in folder: URL, _ place: Saved.Place) -> [String] {
    (disk.names(in: folder) ?? []).filter {
      !Self.isApples($0) && $0 != "Library" && $0 != Folders.keptName
        && Saved.owner(ofFileNamed: $0, in: place) == nil
    }.filter { name in
      !Saved.all.contains { $0.name.text?.hasPrefix("\(name)/") == true }
    }.sorted()
  }
}
