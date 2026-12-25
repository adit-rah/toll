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
  /// `box` is never asked for here. What the box has in the Keychain stays, but for notes.
  func erase(_ what: Erased) async -> Bool
  /// The last look, after everything: stops timers, opens apps and erases what was written meanwhile.
  /// Gives what's there all the same.
  func lookAgain() async -> Set<Erased>
  /// Writes down on this iPhone that every box there's any sign of, here or in iCloud, is to be closed,
  /// and asks the server. That's kept for each box until it's closed or used here again. Nil when it
  /// couldn't be looked at or written down.
  func deleteBoxes() async -> [String: BoxAnswer]?
  /// Asks again about the boxes that are written down to be closed, and no others. Empty when there are
  /// none. Nil when that can't be read now.
  func goOnClosing() async -> [String: BoxAnswer]?
}

/// Where closing one box has got to.
public enum BoxAnswer: String, Codable, Sendable {
  /// The server has said it's closed or gone. It's forgotten in iCloud too.
  case closed
  /// Another iPhone holds it. What's in iCloud is left for that one.
  case elsewhere
  /// No answer yet.
  case waiting
  /// Its keys aren't here to ask with.
  case noKeys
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

  /// What of the boxes, if the page says so.
  var telling: BoxAnswer? {
    switch ending {
    case .heldElsewhere: .elsewhere
    case .couldntCheck: .noKeys
    case .done, .stillGoing: nil
    }
  }

  /// What's still there, to be told: "Your box is still there" isn't all.
  public var stays: [Saved] {
    isDone ? [] : [.erasing] + (left.contains(.box) ? Saved.waitsForBox : [])
  }

  init(left: some Collection<Erased>, isNoteSafe: Bool, boxes: some Collection<BoxAnswer> = []) {
    // A note that couldn't be changed still says "everything".
    let left = left.isEmpty && !isNoteSafe ? [.files] : Array(left)
    self.left = left
    canStartAgain = isNoteSafe && left.allSatisfy { $0 == .box }
    // "Done" only when nothing else can be said.
    ending =
      if !canStartAgain || boxes.contains(.waiting) {
        .stillGoing
      } else if boxes.contains(.noKeys) {
        .couldntCheck
      } else if boxes.contains(.elsewhere) {
        .heldElsewhere
      } else {
        left.isEmpty ? .done : .stillGoing
      }
  }
}

struct EraseNote: Codable, Sendable, Equatable {
  /// Nil in a note that was made ready before anyone asked.
  var asked: Date?
  var left: [Erased]
  /// What the page says of the boxes, until it's been read.
  var telling: BoxAnswer?
  /// What they've read isn't told again.
  var told: [BoxAnswer]?

  static let ready = EraseNote(asked: nil, left: Erased.allCases)
  /// Only the box is left, so whatever is on the phone now came after.
  var isOnlyBox: Bool { left.allSatisfy { $0 == .box } }

  /// The answers there's still something to say about. Once they've been told how it is, that there's
  /// no internet is nothing new.
  func news(_ answers: some Collection<BoxAnswer>) -> [BoxAnswer] {
    let told = told ?? []
    return answers.filter {
      $0 != .closed && !told.contains($0) && ($0 != .waiting || told.isEmpty)
    }
  }
}
