import Foundation

/// For a value that was changed by someone who couldn't see the file, or saw an older one.
extension SavedStore {
  /// `there`, with what `now` changed since `was` on top of it. A `was` of nil is nothing at all.
  ///
  /// It goes field by field, as the file is written: a field that says something else in `now` takes
  /// its place, and entries that are new in a list or a table come beside those that are there. What
  /// doesn't read back that way is tried again with whole fields. A value with no fields is one
  /// answer, and the newest is the answer.
  public func adding(_ now: Value, since was: Value?, to there: Value) -> Value {
    guard let new = Field(of: now, in: self), let old = Field(of: there, in: self) else {
      return now
    }
    let start = (was ?? blank).flatMap { Field(of: $0, in: self) }
    for isWhole in [false, true] {
      let joined = Field.joined(start ?? new.unsaid, new, old, isWhole: isWhole)
      if let value = joined.flatMap({ $0.value(in: self) }) { return value }
    }
    return now
  }
}

/// A part of a file, whatever type it was.
private enum Field: Codable, Equatable {
  case nothing
  case yesOrNo(Bool)
  case whole(Int64)
  case number(Double)
  case text(String)
  case list([Field])
  case fields([String: Field])

  private struct File: Codable { var value: Field }

  init?<Value>(of value: Value, in store: SavedStore<Value>) {
    guard let data = try? store.data(of: value),
      let file = try? JSONDecoder().decode(File.self, from: data)
    else { return nil }
    self = file.value
  }

  func value<Value>(in store: SavedStore<Value>) -> Value? {
    (try? JSONEncoder().encode(self)).flatMap(store.whole(inside:))
  }

  init(from decoder: any Decoder) throws {
    let box = try decoder.singleValueContainer()
    if box.decodeNil() {
      self = .nothing
    } else if let yes = try? box.decode(Bool.self) {
      self = .yesOrNo(yes)
    } else if let whole = try? box.decode(Int64.self) {
      self = .whole(whole)
    } else if let number = try? box.decode(Double.self) {
      self = .number(number)
    } else if let text = try? box.decode(String.self) {
      self = .text(text)
    } else if let list = try? box.decode([Field].self) {
      self = .list(list)
    } else {
      self = .fields(try box.decode([String: Field].self))
    }
  }

  func encode(to encoder: any Encoder) throws {
    var box = encoder.singleValueContainer()
    switch self {
    case .nothing: try box.encodeNil()
    case .yesOrNo(let yes): try box.encode(yes)
    case .whole(let number): try box.encode(number)
    case .number(let number): try box.encode(number)
    case .text(let text): try box.encode(text)
    case .list(let list): try box.encode(list)
    case .fields(let fields): try box.encode(fields)
    }
  }

  /// What it was before anyone said anything, for a type that can't be read from nothing: a switch
  /// that's off and an empty list say nothing. Everything else counts as said.
  var unsaid: Field? {
    switch self {
    case .list: .list([])
    case .fields(let fields): .fields(fields.compactMapValues(\.unsaidInside))
    case .nothing, .yesOrNo, .whole, .number, .text: nil
    }
  }
  private var unsaidInside: Field? {
    switch self {
    case .yesOrNo(false): self
    case .fields: .fields([:])
    default: unsaid
    }
  }

  static func joined(
    _ was: Field?, _ now: Field?, _ there: Field?, isWhole: Bool, isTop: Bool = true
  )
    -> Field?
  {
    if now == was { return there }
    guard let now, let there, there != was, isTop || !isWhole else { return now }
    switch (was, now, there) {
    case (.fields(let was), .fields(let now), .fields(let there)):
      let names = Set(now.keys).union(there.keys)
      let all = names.map {
        ($0, joined(was[$0], now[$0], there[$0], isWhole: isWhole, isTop: false))
      }
      return .fields(
        Dictionary(uniqueKeysWithValues: all.compactMap { name, field in field.map { (name, $0) } })
      )
    case (.list(let was), .list(let now), .list(let there)) where !isWhole:
      let kept = there.filter { !was.contains($0) || now.contains($0) }
      return .list(kept + now.filter { !was.contains($0) && !there.contains($0) })
    default: return now
    }
  }
}
