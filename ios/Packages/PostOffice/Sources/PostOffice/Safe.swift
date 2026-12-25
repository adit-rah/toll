import Foundation
import Synchronization

/// A small locked place for a few named blobs. On iPhone it's the Keychain (`PostOfficeDevice`).
public protocol Safe: Sendable {
  /// Nil only when there's nothing there. Anything else that stops a read is thrown, so what couldn't
  /// be read is never written over.
  func read(_ name: String) throws -> Data?
  /// Nil erases.
  func write(_ data: Data?, to name: String) throws
  /// The names of what's there that start so.
  func names(startingWith prefix: String) throws -> [String]
}

/// For tests and previews.
public final class MemorySafe: Safe {
  private let kept = Mutex<[String: Data]>([:])
  public init() {}
  public func read(_ name: String) -> Data? { kept.withLock { $0[name] } }
  public func write(_ data: Data?, to name: String) { kept.withLock { $0[name] = data } }
  public func names(startingWith prefix: String) -> [String] {
    kept.withLock { $0.keys.filter { $0.hasPrefix(prefix) }.sorted() }
  }
}

/// Something one person's iPhones share, which may run different versions of the app. Writing it back
/// keeps the fields this version has never heard of, at any depth.
protocol SharedByPhones: Codable {
  /// The field that says which thing this is, so one's fields never move to another's.
  static var whose: String? { get }
}

extension SharedByPhones {
  static func keeping(unknownIn old: Data, over new: Data) -> Data {
    // What's unknown is whatever is gone once this version has read the old one and written it out.
    guard let read = try? JSONDecoder().decode(Self.self, from: old),
      let readData = try? JSONEncoder().encode(read),
      let last = object(old), let known = object(readData), let next = object(new)
    else { return new }
    if let whose, !(known[whose] as? NSObject ?? NSNull()).isEqual(next[whose]) { return new }
    let (merged, added) = adding(last, known, to: next)
    guard added,
      let data = try? JSONSerialization.data(withJSONObject: merged, options: .sortedKeys)
    else { return new }
    return data
  }

  private static func object(_ data: Data) -> [String: Any]? {
    (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
  }

  private static func adding(
    _ last: [String: Any], _ known: [String: Any], to next: [String: Any]
  ) -> ([String: Any], added: Bool) {
    var next = next
    var added = false
    for (key, value) in last {
      if let inner = value as? [String: Any] {
        if let read = known[key] as? [String: Any], let mine = next[key] as? [String: Any] {
          let below = adding(inner, read, to: mine)
          if below.added { (next[key], added) = (below.0, true) }
          continue
        }
      }
      if known[key] == nil, next[key] == nil { (next[key], added) = (value, true) }
    }
    return (next, added)
  }
}

extension Safe {
  func load<Value: Decodable>(_ type: Value.Type, _ name: String) throws -> Value? {
    try read(name).map { try JSONDecoder().decode(type, from: $0) }
  }

  func save(_ value: some Encodable, _ name: String) throws {
    var data = try JSONEncoder().encode(value)
    if let shared = value as? any SharedByPhones, let old = try read(name) {
      data = type(of: shared).keeping(unknownIn: old, over: data)
    }
    try write(data, to: name)
  }
}
