import Foundation

/// What "Delete everything" goes through, in this order. Timers stop and apps open first, so whatever
/// happens after that nobody is locked out, and nothing wakes to write what was just erased.
public enum Erased: String, Codable, Sendable, CaseIterable {
  case locks
  /// Friends' notes on the server.
  case box
  case alarms, notifications, places, tasks
  case files, choices, keychain
  case widgets

  /// Whether this may stay behind while someone sets up again: setup keeps nothing in it that
  /// trying once more could lose. Alarms aren't one, since that would cancel a new one.
  var letsSetupGoOn: Bool {
    switch self {
    case .box, .notifications, .places, .tasks, .widgets: true
    case .locks, .alarms, .files, .choices, .keychain: false
    }
  }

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
  /// `box` is never asked for here. While `keepingBox`, what closing the box takes stays in the
  /// Keychain, and nothing else.
  func erase(_ what: Erased, keepingBox: Bool) async -> Bool
  /// The last look, after everything: stops timers, opens apps and erases what was written meanwhile.
  /// Gives what's there all the same.
  func lookAgain(keepingBox: Bool) async -> Set<Erased>
  /// Asks the server to erase the box, and forgets it once it has.
  func closeBox() async -> Bool
  /// Goes on with a closing that couldn't finish, and then forgets what was kept for it. It never
  /// starts one: the box there is now may be a new one. True when no closing is left.
  func finishClosingBox() async -> Bool
  /// The server has erased it by itself by now. Forgets the one that was closing, and no other.
  func forgetClosingBox() async -> Bool
}

public struct EraseResult: Sendable, Equatable {
  /// What couldn't be erased yet. It's tried again every time the app opens.
  public let left: [Erased]
  /// False until the note on the disk can't reach what setup writes. Then nothing may be written: the
  /// next try would erase it. What's left decides: the box, reminders, places, background tasks and
  /// widgets can wait while someone starts again.
  public let canStartAgain: Bool

  public var isDone: Bool { left.isEmpty }

  /// What stays on the phone until the box is closed, to be told: "Your box is still there" isn't all.
  public var stays: [Saved] { left.contains(.box) ? Saved.closesBox : [] }

  init(left: some Collection<Erased>, isNoteSafe: Bool) {
    // A note that couldn't be changed still says "everything".
    let left = left.isEmpty && !isNoteSafe ? [.files] : Array(left)
    self.left = left
    canStartAgain = isNoteSafe && left.allSatisfy(\.letsSetupGoOn)
  }
}

struct EraseNote: Codable, Sendable, Equatable {
  /// Nil in a note that was made ready before anyone asked.
  var asked: Date?
  var left: [Erased]

  static let ready = EraseNote(asked: nil, left: Erased.allCases)
  /// Only what setup doesn't wait for is left, so the rest of what's on the phone now came after.
  var isOnlyLeftovers: Bool { left.allSatisfy(\.letsSetupGoOn) }
}
