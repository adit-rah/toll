import Foundation
import Promises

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
  /// Asks the server to erase the box. `takingOver` is for a box another iPhone holds, when the person
  /// has said they no longer have that iPhone.
  func closeBox(takingOver: Bool) async -> BoxAnswer
  /// Goes on with a closing that got no answer, and then forgets what was kept for it. It never starts
  /// one: the box there is now may be a new one.
  func finishClosingBox() async -> BoxAnswer
  /// Whether Friends is on, on this iPhone, now.
  func hasFriends() async -> Bool
}

/// What's known about the box after asking.
public enum BoxAnswer: String, Codable, Sendable {
  /// Closed or gone, and forgotten in iCloud too. Or there was none.
  case closed
  /// Another iPhone holds it. What's in iCloud is left for that one.
  case elsewhere
  /// No answer yet. All of it stays.
  case waiting
  /// This iPhone had a box, and its keys aren't here to ask with.
  case noKeys

  public var isKnown: Bool { self == .closed || self == .elsewhere }
}

public struct EraseResult: Sendable, Equatable {
  /// What couldn't be erased yet. It's tried again every time the app opens.
  public let left: [Erased]
  /// False until the note on the disk can't reach anything new. Then nothing may be written: the next
  /// try would erase it. Only the box can wait while someone starts again, because it needs the
  /// internet and nothing new is written where it was.
  public let canStartAgain: Bool
  /// What to tell the person.
  public let ending: Deletion

  public var isDone: Bool { ending == .done }

  /// What's still there, to be told: "Your box is still there" isn't all.
  public var stays: [Saved] {
    switch ending {
    case .done: []
    case .stillGoing: [.erasing] + (left.contains(.box) ? Saved.waitsForBox : [])
    case .heldElsewhere: [.erasing] + Saved.waitsForBox.filter(\.place.travels)
    case .couldntCheck: [.erasing] + Saved.waitsForBox.filter { !$0.place.travels }
    }
  }

  init(left: some Collection<Erased>, isNoteSafe: Bool, box: BoxAnswer = .closed) {
    // A note that couldn't be changed still says "everything".
    let left = left.isEmpty && !isNoteSafe ? [.files] : Array(left)
    self.left = left
    canStartAgain = isNoteSafe && left.allSatisfy { $0 == .box }
    ending =
      switch (left, box) {
      case ([], .elsewhere): .heldElsewhere
      case ([], _): .done
      case ([.box], .noKeys): .couldntCheck
      default: .stillGoing
      }
  }
}

struct EraseNote: Codable, Sendable, Equatable {
  /// Nil in a note that was made ready before anyone asked.
  var asked: Date?
  var left: [Erased]
  /// The last answer about the box, while the person still has to hear it or it can still change.
  var box: BoxAnswer?
  /// They've read that it couldn't be checked, so it's looked at again without a word.
  var isTold: Bool?

  static let ready = EraseNote(asked: nil, left: Erased.allCases)
  /// Only the box is left, so whatever is on the phone now came after.
  var isOnlyBox: Bool { left.allSatisfy { $0 == .box } }
}
