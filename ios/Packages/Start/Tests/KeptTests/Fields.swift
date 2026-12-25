import Foundation

@testable import SavedFiles

/// A value taken apart, field by field, whatever its type.
struct Fields {
  /// Every type that was met, written out in full.
  private(set) var met: Set<String> = []
  /// Types that won't be read from nothing, as they are before anyone fills them in.
  var starts: [Any] = []

  /// Fields that still are what they'd be if the file had never had them. Such a field proves nothing:
  /// one that's lost comes back just the same. `new` is the value before anyone filled it in.
  mutating func untouched(_ value: Any, new: Any?, at path: String) -> [String] {
    if let text = Self.leaf(value) {
      let starting = new.flatMap(Self.leaf).map { [$0] } ?? ["false", "0", "0.0", ""]
      return starting.contains(text) ? ["\(path) is still \(text.isEmpty ? "empty" : text)"] : []
    }
    let mirror = Mirror(reflecting: value)
    switch mirror.displayStyle {
    case .optional:
      guard let some = mirror.children.first?.value else { return ["\(path) is still nil"] }
      let was = new.flatMap { Mirror(reflecting: $0).children.first?.value }
      return untouched(some, new: was, at: path)
    case .collection, .set, .dictionary:
      if mirror.children.isEmpty { return ["\(path) is still empty"] }
      return mirror.children.enumerated().flatMap { index, child in
        untouched(child.value, new: nil, at: "\(path)[\(index)]")
      }
    case .enum:
      met.insert(String(reflecting: type(of: value)))
      if let new, Self.flat(new) == Self.flat(value) { return ["\(path) is still \(value)"] }
      return mirror.children.flatMap { untouched($0.value, new: nil, at: path) }
    default:
      met.insert(String(reflecting: type(of: value)))
      let was = (new ?? start(of: type(of: value))).map { Mirror(reflecting: $0) }
      return mirror.children.flatMap { child in
        let name = child.label ?? ""
        // A file says the version of the code that wrote it. Any other makes a sample no app wrote.
        if name == "schema" {
          let own = was?.children.first { $0.label == name }.flatMap { Self.leaf($0.value) }
          return Self.leaf(child.value) == own ? [] : ["\(path).schema is made up"]
        }
        return untouched(
          child.value, new: was?.children.first { $0.label == name }?.value, at: "\(path).\(name)")
      }
    }
  }

  /// Read from a file that says nothing. Nil when the type won't be read without its fields: those
  /// can't be lost in silence.
  private func start(of type: Any.Type) -> Any? {
    if let start = starts.first(where: { Swift.type(of: $0) == type }) { return start }
    return (type as? any Decodable.Type).flatMap {
      try? JSONDecoder().decode($0, from: Data("{}".utf8)) as Any
    }
  }

  /// Each field's path and what's in it. Two values are the same when these are.
  static func flat(_ value: Any, at path: String = "") -> [String: String] {
    if let text = leaf(value) { return [path: text] }
    let mirror = Mirror(reflecting: value)
    var parts: [(String, Any)] = []
    switch mirror.displayStyle {
    case .set:
      // In no order of its own.
      parts = mirror.children.map(\.value).sorted { "\(flat($0))" < "\(flat($1))" }.enumerated()
        .map { ("\($0)", $1) }
    case .dictionary:
      for child in mirror.children {
        let pair = Mirror(reflecting: child.value).children.map(\.value)
        if pair.count == 2 { parts.append(("\(pair[0])", pair[1])) }
      }
    case .optional:
      guard let some = mirror.children.first?.value else { return [path: "nil"] }
      return flat(some, at: path)
    default:
      parts = mirror.children.enumerated().map { ($1.label ?? "\($0)", $1.value) }
    }
    // Something empty, or an enum's case with nothing in it.
    if parts.isEmpty { return [path: mirror.displayStyle == .enum ? "\(value)" : "empty"] }
    return parts.reduce(into: [:]) { all, part in
      all.merge(flat(part.1, at: "\(path).\(part.0)")) { one, _ in one }
    }
  }

  private static func leaf(_ value: Any) -> String? {
    switch value {
    case let date as Date: "\(date.timeIntervalSinceReferenceDate)"
    case let data as Data: data.base64EncodedString()
    case let id as UUID: id.uuidString
    case let link as URL: link.absoluteString
    case let text as String: text
    case let yes as Bool: "\(yes)"
    case let number as any BinaryInteger: "\(number)"
    case let number as Double: "\(number)"
    default: nil
    }
  }
}

/// For a part that writes and reads its file with code of its own.
struct Saves<Value: Sendable>: Sendable {
  let write: @Sendable (Value) throws -> Data
  /// Nil when it can't be read.
  let read: @Sendable (Data) throws -> (Value, lost: Set<String>)?
}

/// A filled-in value of one type that's kept.
struct Filled {
  let faults: @Sendable () -> (faults: [String], met: Set<String>)
  /// The file it would be in.
  let written: @Sendable () throws -> Tree
  /// What the app reads in such a file: each field, and what was left out. Nil when it can't.
  let read: @Sendable (Tree) throws -> (fields: [String: String], lost: Set<String>)?
  /// Whether what's broken in the file costs only itself.
  let isMended: Bool

  /// `new` is the type before anything is in it, where it has one, and `starts` the same for types
  /// inside it that need something from the start.
  /// `unkept` are fields that are left out of the file on purpose, each with its reason.
  /// `saves` is the code the app saves it with, where that's neither a `Format` nor plain JSON.
  /// `inside` is the one field of a type that's only a wrapper, which the file doesn't have.
  init<Value: Codable & Sendable>(
    _ value: Value, new: Value? = nil, starts: [any Sendable] = [], unkept: [String: String] = [:],
    format: Format<Value>? = nil, inside: String? = nil, saves: Saves<Value>? = nil
  ) {
    isMended = format?.new != nil
    written = {
      if let saves { return try Tree(try saves.write(value)) }
      return try Tree(try format?.encode(value) ?? JSONEncoder().encode(value))
    }
    read = { tree in
      let data = try tree.data()
      if let saves { return try saves.read(data).map { (Fields.flat($0), $1) } }
      guard let format else {
        return try (Fields.flat(JSONDecoder().decode(Value.self, from: data)), [])
      }
      guard case .value(let value, let state) = format.quick(data) ?? format.rest(data) else {
        return nil
      }
      let wrapper = inside.map { ".\($0)" } ?? ""
      let fields = Fields.flat(value).map {
        ($0.key.replacing(wrapper, with: "", maxReplacements: 1), $0.value)
      }
      return (Dictionary(uniqueKeysWithValues: fields), state.lost)
    }
    faults = {
      var fields = Fields()
      fields.starts = starts
      let name = "\(Value.self)"
      var found = fields.untouched(value, new: new, at: name)
      do {
        let data = try JSONEncoder().encode(value)
        let read = Fields.flat(try JSONDecoder().decode(Value.self, from: data), at: name)
        let written = Fields.flat(value, at: name)
        var lost = Set(written.keys).union(read.keys).filter { written[$0] != read[$0] }
        for path in unkept.keys where lost.remove(path) == nil {
          found.append("\(path) is kept now, so it's no exception")
        }
        found += lost.sorted().map {
          "\($0) was \(written[$0] ?? "not there"), and came back \(read[$0] ?? "gone")"
        }
      } catch { found.append("\(name) can't be read back: \(error)") }
      return (found, fields.met)
    }
  }
}
