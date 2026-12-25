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
  /// The number of every box there's any sign of, here or in iCloud, that nobody has closed. Nil when
  /// that can't be read now.
  func boxes() async -> Set<String>?
  /// Asks the server to erase each of them, and forgets those it has. No answer about one is that
  /// it couldn't even be begun.
  func close(_ boxes: Set<String>) async -> [String: BoxAnswer]
  /// Asks again about the ones still written down. One that's in use here again is left out.
  func goOnClosing(_ boxes: Set<String>) async -> [String: BoxAnswer]
  /// Once every answer is written down: erases what this iPhone kept to ask with, unless Friends is on
  /// here again.
  func letGo() async -> Bool
}

/// What's known about one box.
public enum BoxAnswer: String, Codable, Sendable {
  /// The server has said it's closed or gone. It's forgotten in iCloud too.
  case closed
  /// Another iPhone holds it. What's in iCloud is left for that one.
  case elsewhere
  /// No answer yet.
  case waiting
  /// Its keys aren't here to ask with.
  case noKeys

  /// Nothing more is needed to ask about it.
  var isKnown: Bool { self == .closed || self == .elsewhere }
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
    case .heldElsewhere:
      [.erasing] + Saved.waitsForBox.filter { $0.place.travels || left.contains(.box) }
    case .couldntCheck: [.erasing] + Saved.waitsForBox
    }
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
  /// Every box there was a sign of, by its number, with the last answer. Nil until it could be looked.
  var boxes: [String: BoxAnswer]?
  /// They've read that one couldn't be checked, so it's looked at again without a word.
  var isTold: Bool?

  static let ready = EraseNote(asked: nil, left: Erased.allCases)
  /// Only the box is left, so whatever is on the phone now came after.
  var isOnlyBox: Bool { left.allSatisfy { $0 == .box } }
  var open: [String: BoxAnswer] { (boxes ?? [:]).filter { $0.value != .closed } }
  /// What the person hasn't read.
  var toTell: [BoxAnswer] { open.values.filter { isTold != true || $0 != .noKeys } }
  /// Nothing more has to be asked with what this iPhone kept.
  var isKnown: Bool { boxes?.values.allSatisfy(\.isKnown) == true }

  mutating func wait(for seen: Set<String>) {
    boxes = (boxes ?? [:]).merging(seen.map { ($0, .waiting) }) { old, _ in old }
  }

  /// One that ends doesn't end the others, and no answer changes nothing.
  mutating func hear(_ answers: [String: BoxAnswer]) {
    for (number, answer) in answers where answer != .waiting || boxes?[number] == nil {
      // The keys went later. Where it is hasn't changed.
      if answer == .noKeys, boxes?[number] == .elsewhere { continue }
      if boxes?[number] != answer { isTold = nil }
      boxes?[number] = answer
    }
  }
}
