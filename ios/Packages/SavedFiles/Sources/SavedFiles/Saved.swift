import Foundation
import Promises

/// One thing the app keeps, and where. A thing that isn't in `Saved.all` can't be written with this
/// package, and the tests fail for any other code that writes it.
public struct Saved: Sendable, Hashable, Identifiable {
  public let file: SavedFile
  public let place: Place
  public let name: Name
  public let opens: Opens
  public let age: Age
  public let goes: Goes
  public let ifUnsaved: IfUnsaved

  public var id: String { "\(place.rawValue)/\(file.id)" }

  public enum Place: String, Sendable, CaseIterable {
    /// The folder the app shares with its extensions. What's straight in it goes in a backup unless
    /// it's marked.
    case shared
    /// A folder in it that's marked to stay out of every backup.
    case kept
    /// The app's own folder.
    case own
    /// The app's own folder for what iPhone may clear away when it needs the room.
    case caches
    /// The app's small settings.
    case choices
    /// The Keychain, on this iPhone only.
    case keychain
    /// iCloud Keychain, on every phone of the same Apple account.
    case iCloudKeychain
    case server
    case alarms, notifications
    /// What holds apps shut, and the timers that wake the lock.
    case shields, timers
    /// Places iPhone watches for arriving and leaving.
    case places
    case tasks
    case widget

    public var isFile: Bool { [.shared, .kept, .own, .caches].contains(self) }
    /// It can turn up on another phone without a backup.
    public var travels: Bool { self == .iCloudKeychain || self == .server }
  }

  public enum Name: Sendable, Hashable {
    case exact(String)
    /// Followed by a number, a date or a word.
    case starting(String)
    /// iPhone keeps it, and it has no name.
    case unnamed

    public func covers(_ name: String) -> Bool {
      switch self {
      case .exact(let exact): name == exact
      case .starting(let start): name.hasPrefix(start)
      case .unnamed: false
      }
    }

    public var text: String? {
      switch self {
      case .exact(let text), .starting(let text): text
      case .unnamed: nil
      }
    }
  }

  /// When iPhone lets anyone open it.
  public enum Opens: Sendable, Hashable {
    /// Even before the phone is first unlocked after a restart. The lock needs that.
    case always
    case afterFirstUnlock
    /// While the phone is unlocked, or if it was opened then.
    case unlocked
  }

  public enum Age: Sendable, Hashable {
    case now
    /// The app before this one wrote it. It's only read, and it goes with "Delete everything".
    case earlier
    /// Nothing writes it any more, and some phones still have it.
    case leftOver
  }

  /// When "Delete everything" takes it. Whatever can be there afterwards says why.
  public enum Goes: Sendable, Hashable {
    case atOnce
    /// Once the deletion that needs it is over.
    case later(String)
    case never(String)
  }

  /// What happens to a change that couldn't be saved.
  public enum IfUnsaved: Sendable, Hashable {
    /// It's kept beside the file and tried again. So is any new file's, unless its row says otherwise.
    case waits
    case isLeft(String)
  }

  /// The row for what waits to be saved in this one. It's beside that file, since it says as much, and
  /// has a name of its own: a new file can be made while the phone is locked, and an old one can't be
  /// opened then.
  public var waiting: Saved? {
    guard ifUnsaved == .waits, place == .kept || place == .shared, age == .now,
      file.writer != .lock, case .exact(let name) = name
    else { return nil }
    return Saved(
      SavedFile(
        "waiting-\(name)", holds: "Your last changes to \(name), not saved in it yet",
        writer: file.writer, kept: .whileTrue, aboutHealth: file.aboutHealth),
      place, opens: opens, ifUnsaved: .isLeft("It's what waits"))
  }

  /// Why it can still be there after "Delete everything". Nil for all that goes at once.
  public var outlasts: String? {
    switch goes {
    case .atOnce: nil
    case .later(let why), .never(let why): why
    }
  }

  init(
    _ file: SavedFile, _ place: Place, _ name: Name? = nil, opens: Opens = .afterFirstUnlock,
    age: Age = .now, goes: Goes = .atOnce, ifUnsaved: IfUnsaved = .waits
  ) {
    self.file = file
    self.place = place
    self.name = name ?? .exact(file.id)
    self.opens = opens
    self.age = age
    self.goes = goes
    self.ifUnsaved = ifUnsaved
  }

  /// Files go in a backup unless they're kept out. The rest only when it says so.
  public var isInBackup: Bool { file.inBackup }

  /// Whether a file with this name is this one, a copy of it kept aside, half of a new one, or
  /// the mark of trying to read it.
  public func covers(fileNamed name: String) -> Bool {
    if self.name.covers(name) { return true }
    guard case .exact(let exact) = self.name else { return false }
    return [Aside.new(exact), Aside.trying(exact)].contains(name)
      || Aside.number(of: name, from: exact) != nil
  }
}

extension Saved {
  /// What a file with this row's name, or one like it, is.
  public enum Beside: Sendable, Equatable {
    case theFile
    /// The next one, before it's whole.
    case new
    /// The mark of reading one that's older, or has something broken in it.
    case trying
    /// A copy of one that couldn't be read, or not all of it.
    case aside
  }

  /// Nil for a file that isn't this row's.
  public func beside(fileNamed name: String) -> Beside? {
    guard covers(fileNamed: name) else { return nil }
    guard case .exact(let exact) = self.name, name != exact else { return .theFile }
    return switch name {
    case Aside.new(exact): .new
    case Aside.trying(exact): .trying
    default: .aside
    }
  }
}

/// The names of what's written beside a file: the next one before it's whole, what couldn't be read,
/// and a mark while it's tried.
enum Aside {
  static func new(_ name: String) -> String { name + ".new" }
  /// The mark of an `Attempt`.
  static func trying(_ name: String) -> String { name + ".trying" }

  static func name(_ name: String, _ number: Int) -> String {
    let (stem, end) = split(name)
    return "\(stem).aside-\(number)\(end)"
  }

  static func number(of aside: String, from name: String) -> Int? {
    let (stem, end) = split(name)
    guard aside.hasPrefix(stem + ".aside-"), aside.hasSuffix(end) else { return nil }
    return Int(aside.dropFirst(stem.count + 7).dropLast(end.count))
  }

  private static func split(_ name: String) -> (String, String) {
    guard let dot = name.lastIndex(of: ".") else { return (name, "") }
    return (String(name[..<dot]), String(name[dot...]))
  }
}
