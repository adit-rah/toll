import Foundation

/// JSON as it's written, to take one entry out or put one in and leave every other byte as it was.
/// Taking the whole file apart and putting it together again takes many times as long as reading it.
/// JSON that isn't whole gives nil, and never a crash.
struct JSONText {
  private(set) var bytes: [UInt8]

  init(_ data: Data) { bytes = [UInt8](data) }

  /// Takes out what's at `path`, or the nearest thing around it that's there. Gives where that was, or
  /// nil when it would be all of it.
  mutating func cut(_ path: [any CodingKey]) -> [any CodingKey]? {
    var entry: Range<Int>?
    var value = afterSpace(0)
    var depth = 0
    for key in path {
      guard let found = find(key, in: value) else { break }
      entry = found.entry
      value = found.value
      depth += 1
    }
    guard let entry, let end = byte(afterSpace(entry.upperBound)) else { return nil }
    var cut = entry
    if end == Self.comma {
      cut = entry.lowerBound..<afterSpace(entry.upperBound) + 1
    } else if let before = bytes[..<entry.lowerBound].lastIndex(where: { !Self.isSpace($0) }),
      bytes[before] == Self.comma
    {
      cut = before..<entry.upperBound
    }
    bytes.removeSubrange(cut)
    return Array(path.prefix(depth))
  }

  /// Puts a field first in what's at `path`. False when there's no such place, or one has that name.
  mutating func put(_ value: ArraySlice<UInt8>, named name: any CodingKey, in path: [any CodingKey])
    -> Bool
  {
    guard let place = start(of: path), byte(place) == Self.brace, find(name, in: place) == nil,
      let quoted = try? JSONEncoder().encode(name.stringValue)
    else { return false }
    let isFirst = byte(afterSpace(place + 1)) == Self.closeBrace
    let field = [UInt8](quoted) + [Self.colon] + value + (isFirst ? [] : [Self.comma])
    bytes.insert(contentsOf: field, at: place + 1)
    return true
  }

  func value(at path: [any CodingKey]) -> ArraySlice<UInt8>? {
    start(of: path).flatMap { start in afterValue(start).map { bytes[start..<$0] } }
  }

  private func start(of path: [any CodingKey]) -> Int? {
    path.reduce(afterSpace(0)) { value, key in value.flatMap { find(key, in: $0)?.value } }
  }

  /// An entry with its name, and where its value starts.
  private func find(_ key: any CodingKey, in value: Int) -> (entry: Range<Int>, value: Int)? {
    guard let open = byte(value), open == Self.brace || open == Self.bracket else { return nil }
    var at = afterSpace(value + 1)
    var index = 0
    while let next = byte(at), next != Self.closeBrace, next != Self.closeBracket {
      let start = at
      var isIt = index == key.intValue
      if open == Self.brace {
        guard next == Self.quote, let end = afterString(at) else { return nil }
        isIt = name(start..<end) == key.stringValue
        let colon = afterSpace(end)
        guard byte(colon) == Self.colon else { return nil }
        at = afterSpace(colon + 1)
      }
      guard let end = afterValue(at) else { return nil }
      if isIt { return (start..<end, at) }
      at = afterSpace(end)
      if byte(at) == Self.comma { at = afterSpace(at + 1) }
      index += 1
    }
    return nil
  }

  private func name(_ quoted: Range<Int>) -> String? {
    let inside = bytes[quoted].dropFirst().dropLast()
    guard inside.contains(Self.backslash) else { return String(decoding: inside, as: UTF8.self) }
    return try? JSONDecoder().decode(String.self, from: Data(bytes[quoted]))
  }

  private func afterValue(_ start: Int) -> Int? {
    var (at, depth) = (start, 0)
    while let next = byte(at) {
      switch next {
      case Self.quote:
        guard let end = afterString(at) else { return nil }
        at = end
      case Self.brace, Self.bracket:
        depth += 1
        at += 1
      case Self.closeBrace, Self.closeBracket:
        // The end of what this value is in.
        if depth == 0 { return at > start ? at : nil }
        depth -= 1
        at += 1
      case Self.comma where depth == 0: return at > start ? at : nil
      case let space where depth == 0 && Self.isSpace(space): return at
      default:
        at += 1
        continue
      }
      if depth == 0 { return at }
    }
    return depth == 0 && at > start ? at : nil
  }

  private func afterString(_ start: Int) -> Int? {
    var at = start + 1
    while let next = byte(at) {
      if next == Self.quote { return at + 1 }
      at += next == Self.backslash ? 2 : 1
    }
    return nil
  }

  private func afterSpace(_ start: Int) -> Int {
    var at = start
    while let next = byte(at), Self.isSpace(next) { at += 1 }
    return at
  }

  private func byte(_ at: Int) -> UInt8? { at < bytes.count ? bytes[at] : nil }

  private static func isSpace(_ byte: UInt8) -> Bool {
    byte == 0x20 || byte == 0x0A || byte == 0x0D || byte == 0x09
  }
  private static let quote = UInt8(ascii: "\"")
  private static let backslash = UInt8(ascii: "\\")
  private static let comma = UInt8(ascii: ",")
  private static let colon = UInt8(ascii: ":")
  private static let brace = UInt8(ascii: "{")
  private static let closeBrace = UInt8(ascii: "}")
  private static let bracket = UInt8(ascii: "[")
  private static let closeBracket = UInt8(ascii: "]")
}
