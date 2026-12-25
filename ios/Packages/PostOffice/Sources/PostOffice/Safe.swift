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

extension Safe {
  func load<Value: Decodable>(_ type: Value.Type, _ name: String) throws -> Value? {
    try read(name).map { try JSONDecoder().decode(type, from: $0) }
  }

  func save(_ value: some Encodable, _ name: String) throws {
    try write(try JSONEncoder().encode(value), to: name)
  }
}
