import Foundation

/// A value that may be one this version can't read.
private struct Lossy<Value: Decodable>: Decodable {
  let value: Value?
  // Asked of the decoder, not the type: bytes and dates are written the decoder's way, not their own.
  init(from decoder: any Decoder) throws {
    value = try? decoder.singleValueContainer().decode(Value.self)
  }
}

extension KeyedDecodingContainer {
  /// The entries that can be read. A missing or unreadable list is an empty one.
  public func entries<Value: Decodable>(_ key: Key) -> [Value] {
    let all = (try? decodeIfPresent([Lossy<Value>].self, forKey: key)) ?? nil
    return all?.compactMap(\.value) ?? []
  }

  public func entries<Value: Decodable>(_ key: Key) -> [String: Value] {
    let all = (try? decodeIfPresent([String: Lossy<Value>].self, forKey: key)) ?? nil
    return all?.compactMapValues(\.value) ?? [:]
  }
}
