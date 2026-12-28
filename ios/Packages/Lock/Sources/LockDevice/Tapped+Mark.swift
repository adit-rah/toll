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
