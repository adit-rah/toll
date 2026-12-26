import Foundation
import SavedFiles

/// What a file had, as far as anyone here could tell.
enum Had<Value: Sendable>: Sendable {
  /// Nobody could look. What's held over it is only what was said since, and never the whole file.
  case unseen
  /// It was there, and nothing in it could be read.
  case broken
  /// As much of it as could be read. Nil when there was no file.
  case this(Value?)

  init(_ reading: SavedStore<Value>.Reading) where Value: Codable {
    self =
      switch reading {
      case .value(let value), .part(let value, _): .this(value)
      case .nothing: .this(nil)
      case .unreadable: .broken
      case .shut, .newer: .unseen
      }
  }

  /// Nil when it isn't known.
  var value: Value?? { if case .this(let value) = self { .some(value) } else { nil } }
}

/// What a `KeptStore` knows.
struct KeptState<Value: Codable & Sendable & Equatable>: Sendable {
  struct Held: Sendable {
    var was: Had<Value>
    var now: Value
  }
  /// What's on the disk beside the file.
  enum Beside: Sendable {
    case nothing
    /// A change this version kept there.
    case ours
    /// It can't be opened just now, so nobody knows whose it is.
    case shut
    /// A newer version of the app kept it. Only that version may take it up, or away.
    case newer
  }

  /// The file as whoever uses this knows it, once it's been read or written. What another program added
  /// since isn't in it, so it's never taken for something they took out.
  var known = Had<Value>.unseen
  var held: Held?
  /// The file as whoever writes it takes it to be. They may go on with what they said while nobody could
  /// look, long after someone has.
  var seen = Had<Value>.unseen
  var last = (wrote: SavedStore<Value>.Wrote.notNow, at: Date.distantPast)
  var beside = Beside.nothing
  /// What an earlier opening of the app left has been looked at.
  var hasTakenUp = false
  /// Something newer was saved while that couldn't be opened.
  var isLeftOutOfDate = false
}
