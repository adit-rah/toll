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
/// keeps the fields this version has never heard of.
protocol SharedByPhones: Codable {
  associatedtype CodingKeys: CodingKey, CaseIterable
  /// The field that says which thing this is, so one's fields never move to another's.
  static var whose: CodingKeys? { get }
}

extension SharedByPhones {
  static func keeping(unknownIn old: Data, over new: Data) -> Data {
    guard var next = (try? JSONSerialization.jsonObject(with: new)) as? [String: Any],
      let last = (try? JSONSerialization.jsonObject(with: old)) as? [String: Any]
    else { return new }
    if let key = whose?.stringValue,
      !NSDictionary(object: last[key] as Any, forKey: key as NSString).isEqual(
        to: [key: next[key] as Any])
    {
      return new
    }
    let known = Set(CodingKeys.allCases.map(\.stringValue))
    let unknown = last.filter { !known.contains($0.key) }
    guard !unknown.isEmpty else { return new }
    next.merge(unknown) { mine, _ in mine }
    return (try? JSONSerialization.data(withJSONObject: next, options: .sortedKeys)) ?? new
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
