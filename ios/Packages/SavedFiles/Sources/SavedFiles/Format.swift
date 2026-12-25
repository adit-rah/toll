import Foundation

/// How a file is written: its version and what it holds. A file from an earlier version goes through
/// every step after it, on the file as it was written. One bad entry costs that entry, and no more.
public struct Format<Value: Codable & Sendable>: Sendable {
  public typealias Step = @Sendable ([String: Any]) -> [String: Any]
  /// Takes out what can be read and can't be true, and names the fields it was in.
  public typealias Sense = @Sendable (inout Value) -> Set<String>

  public let schema: Int
  /// The step from each version to the next, by the version it starts from.
  private let steps: [Int: Step]
  let new: Value?
  private let sense: Sense

  /// `new` is the value before anyone has filled it in. With it, a field that's missing or broken
  /// starts over instead of taking the whole file with it, and is named in what was lost.
  public init(
    schema: Int = 1, steps: [Int: Step] = [:], new: Value? = nil,
    sense: @escaping Sense = { _ in [] }
  ) {
    self.schema = schema
    self.steps = steps
    self.new = new
    self.sense = sense
  }

  enum Read {
    case value(Value, FileState)
    case newer
    case unreadable
  }

  private struct Written<Holds: Codable>: Codable {
    var schema: Int
    var value: Holds
  }

  /// A value as its file would have it, for keeping it somewhere else meanwhile.
  public func data(of value: Value) throws -> Data { try encode(value) }

  /// Nil when any of it is lost by reading it.
  public func whole(_ data: Data) -> Value? {
    guard case .value(let value, let state) = quick(data) ?? rest(data), state.lost.isEmpty else {
      return nil
    }
    return value
  }

  func encode(_ value: Value) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try encoder.encode(Written(schema: schema, value: value))
  }

  /// What nearly every file is: today's and whole, or not for this version to read. It's gone through
  /// once. Nil when there's more to it, and that's for `rest`.
  func quick(_ data: Data) -> Read? {
    if let whole = try? JSONDecoder().decode(Written<Value>.self, from: data),
      whole.schema == schema
    {
      return sensible(whole.value, FileState())
    }
    guard let head = FileHead(data) else { return .unreadable }
    return head.schema > schema ? .newer : nil
  }

  func isWhole(_ data: Data) -> Bool { quick(data) != nil }

  /// A file in an older shape, or with something broken in it.
  func rest(_ data: Data) -> Read {
    guard let head = FileHead(data) else { return .unreadable }
    var bare = data
    if head.schema < schema {
      guard let moved = moved(data, head) else { return .unreadable }
      bare = moved
    } else if head.isWrapped {
      guard let value = JSONText(data).value(at: [FileHead.Keys.value]) else { return .unreadable }
      bare = Data(value)
    }
    let fresh = new.flatMap { try? JSONEncoder().encode($0) }.map(JSONText.init)
    guard let (value, lost) = Mend(new: fresh).read(Value.self, from: bare) else {
      return .unreadable
    }
    return sensible(value, FileState(lost: lost, isOlder: head.schema < schema))
  }

  private func sensible(_ value: Value, _ state: FileState) -> Read {
    var (value, state) = (value, state)
    state.lost.formUnion(sense(&value))
    return .value(value, state)
  }

  /// An older file, through every step to today's shape.
  private func moved(_ data: Data, _ head: FileHead) -> Data? {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      var value = head.isWrapped ? object["value"] as? [String: Any] : object
    else { return nil }
    for version in max(1, head.schema)..<schema {
      guard let step = steps[version] else { return nil }
      value = step(value)
    }
    // Asked first: what isn't JSON would stop the app.
    guard JSONSerialization.isValidJSONObject(value) else { return nil }
    return try? JSONSerialization.data(withJSONObject: value)
  }
}

/// What a file was like that could be read.
struct FileState: Equatable {
  /// The fields that had something in them that couldn't be read, or couldn't be true.
  var lost: Set<String> = []
  var isOlder = false

  /// Writing the value would lose something the file has.
  var isWorthKeeping: Bool { !lost.isEmpty || isOlder }
}

/// What's asked of a file when it isn't simply today's.
private struct FileHead: Decodable {
  /// A file with no version is the first one.
  let schema: Int
  let isWrapped: Bool

  enum Keys: String, CodingKey { case schema, value }

  init?(_ data: Data) {
    guard let head = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
    self = head
  }

  init(from decoder: any Decoder) throws {
    let box = try decoder.container(keyedBy: Keys.self)
    schema = (try? box.decode(Int.self, forKey: .schema)) ?? 1
    isWrapped = box.contains(.schema) && box.contains(.value)
  }
}
