import Foundation
import Promises

/// A value as a file holds it. Asking for something that isn't there gives nil, so one odd value never
/// costs the rest.
struct Raw {
  let value: Any?

  init(_ value: Any?) { self.value = value is NSNull ? nil : value }

  init?(json: Data) {
    guard let value = try? JSONSerialization.jsonObject(with: json) else { return nil }
    self.init(value)
  }

  subscript(_ key: String) -> Raw { Raw((value as? [String: Any])?[key]) }

  var text: String? { value as? String }
  var int: Int? { value as? Int }
  var number: Double? { value as? Double ?? (value as? Int).map(Double.init) }
  var bool: Bool? { value as? Bool }
  var date: Date? { text.flatMap { try? Date($0, strategy: .iso8601) } }
  var data: Data? { text.flatMap { Data(base64Encoded: $0) } }
  var list: [Raw] { (value as? [Any] ?? []).map(Raw.init) }
  var map: [String: Raw] { (value as? [String: Any] ?? [:]).mapValues { Raw($0) } }

  /// "22:30".
  var time: TimeOfDay? {
    guard let parts = text?.split(separator: ":"), parts.count == 2, let hour = Int(parts[0]),
      let minute = Int(parts[1]), (0...23).contains(hour), (0...59).contains(minute)
    else { return nil }
    return TimeOfDay(hour, minute)
  }
}
