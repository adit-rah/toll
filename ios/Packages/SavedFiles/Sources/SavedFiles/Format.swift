import Foundation

/// How a file is written: its version and what it holds. A file from an earlier version goes through
/// every step after it, on the file as it was written.
public struct Format<Value: Codable & Sendable>: Sendable {
  public typealias Step = @Sendable ([String: Any]) -> [String: Any]

  public let schema: Int
  /// The step from each version to the next, by the version it starts from.
  private let steps: [Int: Step]

  public init(schema: Int = 1, steps: [Int: Step] = [:]) {
    self.schema = schema
    self.steps = steps
  }

  enum Read {
    case value(Value)
    case newer
    case unreadable
  }

  private struct Written<Holds: Codable>: Codable {
    var schema: Int
    var value: Holds
  }

  func encode(_ value: Value) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try encoder.encode(Written(schema: schema, value: value))
  }

  /// A file with no version is the first one.
  func decode(_ data: Data) -> Read {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return .unreadable
    }
    let written = object["schema"] as? Int ?? 1
    if written > schema { return .newer }
    let isWrapped = object["schema"] != nil && object["value"] != nil
    if written == schema, isWrapped {
      return (try? JSONDecoder().decode(Written<Value>.self, from: data)).map { .value($0.value) }
        ?? .unreadable
    }
    guard var value = isWrapped ? object["value"] as? [String: Any] : object else {
      return .unreadable
    }
    for version in max(1, written)..<max(1, written, schema) {
      guard let step = steps[version] else { return .unreadable }
      value = step(value)
    }
    guard let json = try? JSONSerialization.data(withJSONObject: value),
      let read = try? JSONDecoder().decode(Value.self, from: json)
    else { return .unreadable }
    return .value(read)
  }
}
