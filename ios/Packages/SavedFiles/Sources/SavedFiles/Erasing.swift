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

  /// What can be taken away one by one, so that trying again touches nothing made since.
  var isNamed: Bool {
    switch self {
    case .notifications, .places, .tasks: true
    case .locks, .box, .alarms, .files, .choices, .keychain, .widgets: false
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
  /// What's there of reminders, places or background tasks, by name. Nil when iPhone can't tell.
  func names(of what: Erased) async -> [String]?
  /// Takes away these and no others. True when none of them is left.
  func erase(_ what: Erased, named: [String]) async -> Bool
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

  /// False when it couldn't be written down that everything is to go, and so nothing went.
  public let began: Bool

  public var isDone: Bool { left.isEmpty }

  /// Everything is still there, and can be used as before.
  public static let notBegun = EraseResult()

  private init() {
    left = Erased.allCases
    canStartAgain = true
    began = false
  }

  /// What stays on the phone until the box is closed, to be told: "Your box is still there" isn't all.
  public var stays: [Saved] { began && left.contains(.box) ? Saved.closesBox : [] }

  /// `isNamed` is false while what's left couldn't be told apart from what setup would add.
  init(left: some Collection<Erased>, isNoteSafe: Bool, isNamed: Bool = true) {
    // A note that couldn't be changed still says "everything".
    let left = left.isEmpty && !isNoteSafe ? [.files] : Array(left)
    self.left = left
    began = true
    canStartAgain = isNoteSafe && isNamed && left.allSatisfy(\.letsSetupGoOn)
  }
}

struct EraseNote: Codable, Sendable, Equatable {
  /// Nil in a note that was made ready before anyone asked.
  var asked: Date?
  var left: [Erased]
  /// What was still there when it was over, by `Erased`, for what's taken away by name.
  var names: [String: [String]]?

  static let ready = EraseNote(asked: nil, left: Erased.allCases)
  /// Only what setup doesn't wait for is left, and it can be told from what came after.
  var isOnlyLeftovers: Bool { isNamed && left.allSatisfy(\.letsSetupGoOn) }
  var isNamed: Bool { left.allSatisfy { !$0.isNamed || names?[$0.rawValue] != nil } }
}
