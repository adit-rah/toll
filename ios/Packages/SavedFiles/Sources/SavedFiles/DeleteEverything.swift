import Foundation

/// What "Delete everything" goes through, in this order. Apps unlock first, so whatever happens after
/// that nobody is locked out.
public enum Erased: String, Codable, Sendable, CaseIterable {
  case locks
  /// Friends' notes on the server.
  case box
  case alarms, notifications, places, tasks
  case files, choices, keychain
  case widgets

  /// Every place in the list is erased by one of these.
  static func by(_ place: Saved.Place) -> Erased {
    switch place {
    case .shared, .kept, .own: .files
    case .choices: .choices
    case .keychain, .iCloudKeychain: .keychain
    case .server: .box
    case .alarms: .alarms
    case .notifications: .notifications
    case .shields, .timers: .locks
    case .places: .places
    case .tasks: .tasks
    case .widget: .widgets
    }
  }
}

/// The phone, as deleting needs it. Every one of these can be done again and again, and answers whether
/// nothing is left.
public protocol ErasingPhone: Sendable {
  /// `box` is never asked for here. While `keepingBox`, the keys to the box stay: without them it
  /// can't be closed.
  func erase(_ what: Erased, keepingBox: Bool) async -> Bool
  /// Clears what holds apps shut and stops every timer, without asking the lock: by now its file is
  /// gone, and it would write a new one.
  func openApps() async -> Bool
  /// Asks the server to erase the box, and forgets it once it has.
  func closeBox() async -> Bool
  /// Goes on with a closing that couldn't finish. It never starts one: the box there is now may be a
  /// new one. True when no closing is left.
  func finishClosingBox() async -> Bool
  /// The server has erased it by itself by now. Forgets the one that was closing, and no other.
  func forgetClosingBox() async -> Bool
}

public struct EraseResult: Sendable, Equatable {
  /// What couldn't be erased yet. It's tried again every time the app opens.
  public let left: [Erased]

  /// Only the box can wait while someone starts again. It needs the internet, and nothing new is
  /// written where it was.
  public var canStartAgain: Bool { left.allSatisfy { $0 == .box } }
  public var isDone: Bool { left.isEmpty }
}

struct EraseNote: Codable, Sendable, Equatable {
  var asked: Date
  var left: [Erased]
}

/// Erases everything on the list, and remembers what it couldn't until it could.
public struct DeleteEverything: Sendable {
  /// The server erases a box nobody opens after 90 days, at most 8 days later.
  static let boxLasts: TimeInterval = 98 * 86_400

  private let note: SavedStore<EraseNote>
  private let phone: any ErasingPhone

  /// `shared` is the folder the app shares with its extensions. Nil never happens for this file.
  public init?(phone: any ErasingPhone, shared: URL, disk: any Disk = PhoneDisk()) {
    guard let note = SavedStore<EraseNote>(.erasing, in: shared, disk: disk) else { return nil }
    self.note = note
    self.phone = phone
  }

  /// Someone asked for it, and said yes.
  public func start(at now: Date) async -> EraseResult {
    // On a full disk this may fail. Erasing makes room, so it goes on, and the note is tried again.
    note.write(EraseNote(asked: now, left: Erased.allCases))
    return await all(asked: now)
  }

  /// For every launch, before anything else is read or written. Nil when nothing was asked or it's done.
  public func goOn(at now: Date) async -> EraseResult? {
    guard let begun = note.read().value else { return nil }
    if !EraseResult(left: begun.left).canStartAgain { return await all(asked: begun.asked) }
    var isGone = await phone.finishClosingBox()
    if !isGone, now.timeIntervalSince(begun.asked) > Self.boxLasts {
      isGone = await phone.forgetClosingBox()
    }
    return finish(EraseResult(left: isGone ? [] : [.box]), asked: begun.asked)
  }

  private func all(asked: Date) async -> EraseResult {
    var left: Set<Erased> = []
    for what in Erased.allCases {
      let isGone =
        what == .box
        ? await phone.closeBox() : await phone.erase(what, keepingBox: left.contains(.box))
      if !isGone { left.insert(what) }
    }
    // A timer that went off meanwhile may have locked again.
    if await phone.openApps() { left.remove(.locks) } else { left.insert(.locks) }
    return finish(EraseResult(left: Erased.allCases.filter(left.contains)), asked: asked)
  }

  private func finish(_ result: EraseResult, asked: Date) -> EraseResult {
    if result.isDone {
      note.delete()
    } else {
      note.write(EraseNote(asked: asked, left: result.left))
    }
    return result
  }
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
