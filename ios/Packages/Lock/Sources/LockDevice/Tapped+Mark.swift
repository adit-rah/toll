import Foundation
import LockRules

extension Tapped {
  /// A number worked out from iPhone's word for the app. It tells one from another, and nobody can get
  /// the app back from it.
  init(_ one: (any Encodable)?) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let data = one.flatMap { try? encoder.encode($0) }
    self.init(
      mark: data.map { data in
        String(
          data.reduce(0xcbf2_9ce4_8422_2325 as UInt64) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 },
          radix: 36)
      })
  }
}

extension Data {
  /// A lock's file without the marks, and byte for byte the same but for them. It's done on the text,
  /// because the file is broken, and may be cut off anywhere.
  var withoutMarks: Data {
    var data = self
    data.empty("\"asked\":{", until: "}")
    data.empty("\"askedFrom\":{", until: "}")
    data.empty("\"from\":\"", until: "\"", inEach: "\"unlock\":{")
    return data
  }

  /// Puts `null` where the value was that `start` begins and `end` ends, or the file does. With `outer`
  /// it's only looked for inside one of those, up to its first brace.
  private mutating func empty(_ start: String, until end: String, inEach outer: String? = nil) {
    var from = startIndex
    while from < endIndex {
      var within = from..<endIndex
      if let outer {
        guard let opened = range(of: Data(outer.utf8), in: within) else { return }
        let closed = self[opened.upperBound...].firstIndex(of: UInt8(ascii: "}")) ?? endIndex
        within = opened.upperBound..<closed
        from = closed
      }
      guard let found = range(of: Data(start.utf8), in: within) else {
        if outer == nil { return }
        continue
      }
      let last = range(of: Data(end.utf8), in: found.upperBound..<endIndex)?.upperBound ?? endIndex
      // Its name and the colon stay.
      let value = (found.upperBound - 1)..<last
      replaceSubrange(value, with: Data("null".utf8))
      from = value.lowerBound
    }
  }
}
