import Foundation

/// Any JSON, for what this version can't read: it's kept as it was.
enum Unread: Codable, Sendable, Equatable {
  case nothing
  case flag(Bool)
  case whole(Int64)
  case large(UInt64)
  case number(Double)
  case text(String)
  case list([Unread])
  case fields([String: Unread])

  init(from decoder: any Decoder) throws {
    let one = try decoder.singleValueContainer()
    if one.decodeNil() {
      self = .nothing
    } else if let flag = try? one.decode(Bool.self) {
      self = .flag(flag)
    } else if let whole = try? one.decode(Int64.self) {
      self = .whole(whole)
    } else if let large = try? one.decode(UInt64.self) {
      self = .large(large)
    } else if let number = try? one.decode(Double.self) {
      self = .number(number)
    } else if let text = try? one.decode(String.self) {
      self = .text(text)
    } else if let list = try? one.decode([Unread].self) {
      self = .list(list)
    } else {
      self = .fields(try one.decode([String: Unread].self))
    }
  }

  func encode(to encoder: any Encoder) throws {
    var one = encoder.singleValueContainer()
    switch self {
    case .nothing: try one.encodeNil()
    case .flag(let flag): try one.encode(flag)
    case .whole(let whole): try one.encode(whole)
    case .large(let large): try one.encode(large)
    case .number(let number): try one.encode(number)
    case .text(let text): try one.encode(text)
    case .list(let list): try one.encode(list)
    case .fields(let fields): try one.encode(fields)
    }
  }

  /// Nil when it isn't one.
  func read<Value: Decodable>(_ type: Value.Type) -> Value? {
    (try? JSONEncoder().encode(self)).flatMap { try? JSONDecoder().decode(type, from: $0) }
  }

  /// `new` over `old`, where `known` is what this version made of `old`. Only what has changed since
  /// is written, so what a newer version put there stays, inside other values too.
  static func write(_ new: Unread, over old: Unread, known: Unread) -> Unread {
    if new == known { return old }
    guard case .fields(let new) = new, case .fields(let old) = old, case .fields(let known) = known
    else { return new }
    var all = new
    for (name, was) in old {
      if let read = known[name] {
        if let now = new[name] { all[name] = write(now, over: was, known: read) }
      } else {
        all[name] = new[name] ?? was
      }
    }
    return .fields(all)
  }
}

/// One entry of a list, read by itself, so one that can't be read doesn't take the others with it.
private struct Entry<Value: Decodable>: Decodable {
  var value: Value?
  var unread: Unread?

  init(from decoder: any Decoder) throws {
    // Asked of a container, not of the type: data is written as text, and only a container knows.
    value = try? decoder.singleValueContainer().decode(Value.self)
    if value == nil { unread = try Unread(from: decoder) }
  }
}

extension KeyedDecodingContainer {
  /// For a field that some version didn't write.
  func value<Value: Decodable>(_ key: Key, or missing: Value) throws -> Value {
    try decodeIfPresent(Value.self, forKey: key) ?? missing
  }

  /// What can be read of a list. The rest is added to `unread`, by the list's name.
  func each<Value: Decodable>(_ key: Key, unread: inout [String: [Unread]]) throws -> [Value] {
    let entries = try value(key, or: [Entry<Value>]())
    let rest = entries.compactMap(\.unread)
    if !rest.isEmpty { unread[key.stringValue, default: []] += rest }
    return entries.compactMap(\.value)
  }
}
