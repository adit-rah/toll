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
  /// `box` is never asked for here. `keepingBox` while the server hasn't answered about the box: what
  /// closing it takes stays in the Keychain, and nothing else.
  func erase(_ what: Erased, keepingBox: Bool) async -> Bool
  /// The last look, after everything: stops timers, opens apps and erases what was written meanwhile.
  /// Gives what's there all the same.
  func lookAgain(keepingBox: Bool) async -> Set<Erased>
  /// Asks the server to erase the box. True once it has answered: closed or gone, and the box is
  /// forgotten in iCloud too, or held by another iPhone, and what's in iCloud is left for that one.
  func closeBox() async -> Bool
  /// Goes on with a closing that got no answer, and then forgets what was kept for it. It never starts
  /// one: the box there is now may be a new one. True when no closing is left.
  func finishClosingBox() async -> Bool
}

public struct EraseResult: Sendable, Equatable {
  /// What couldn't be erased yet. It's tried again every time the app opens.
  public let left: [Erased]
  /// False until the note on the disk can't reach anything new. Then nothing may be written: the next
  /// try would erase it. Only the box can wait while someone starts again, because it needs the
  /// internet and nothing new is written where it was.
  public let canStartAgain: Bool

  public var isDone: Bool { left.isEmpty }

  /// What stays until the server has answered, to be told: "Your box is still there" isn't all.
  public var stays: [Saved] { left.contains(.box) ? Saved.waitsForBox : [] }

  init(left: some Collection<Erased>, isNoteSafe: Bool) {
    // A note that couldn't be changed still says "everything".
    let left = left.isEmpty && !isNoteSafe ? [.files] : Array(left)
    self.left = left
    canStartAgain = isNoteSafe && left.allSatisfy { $0 == .box }
  }
}

struct EraseNote: Codable, Sendable, Equatable {
  /// Nil in a note that was made ready before anyone asked.
  var asked: Date?
  var left: [Erased]

  static let ready = EraseNote(asked: nil, left: Erased.allCases)
  /// Only the box is left, so whatever is on the phone now came after.
  var isOnlyBox: Bool { left.allSatisfy { $0 == .box } }
}
