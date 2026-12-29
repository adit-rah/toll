import Foundation

/// The name and type of something one feature keeps and only its own pages read. It's declared in that
/// feature, so adding a feature changes nothing here. What more than one part reads is a `Fact`.
public struct OwnKey<Value: Codable & Sendable & Equatable>: Sendable {
  public let id: String
  public init(_ id: String) { self.id = id }
}

public struct OwnState: Codable, Sendable, Equatable {
  private var held: [String: Data] = [:]
  public init() {}

  public subscript<V>(_ key: OwnKey<V>) -> V? {
    get { held[key.id].flatMap { try? JSONDecoder().decode(V.self, from: $0) } }
    set { held[key.id] = newValue.flatMap { try? Encoded.encoder.encode($0) } }
  }
}

/// A command only one feature understands. It goes to the part that declared it, by name.
public struct OwnCommand: Codable, Sendable, Equatable {
  public let part: String
  private let command: Data

  public init(_ part: String, _ command: some Encodable) throws {
    self.part = part
    self.command = try Encoded.encoder.encode(command)
  }

  /// Nil when it's another part's, or from a build that knows more.
  public func read<C: Decodable>(as type: C.Type, for part: String) -> C? {
    part == self.part ? try? JSONDecoder().decode(C.self, from: command) : nil
  }
}

enum Encoded {
  /// The same value always gives the same bytes, so equal means equal.
  static let encoder: JSONEncoder = {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return encoder
  }()
  /// Made once: a decoder is slow to make, and facts are read thousands of times in a minute.
  static let decoder = JSONDecoder()
}

extension OwnKey where Value == Bool {
  /// Set once a window can be made into a picture and shared. Until then nothing offers to.
  public static var sharesWindows: Self { .init("app.sharesWindows") }
}
