import Foundation
import Promises
import Testing

@testable import EarlierFiles

/// What someone's phone held, in every shape the earlier app ever wrote it: the night's lock on since
/// 10:30 pm on 17 November, studying at the library on weekdays, and home.
enum Samples {
  static let all = [
    "v1", "v2-01-blocks", "v2-02-door-app", "v2-03-screen-time", "v2-04-only-at-place",
    "v2-05-pause", "v2-06-cards", "v2-07-heads-up", "v2-08-gap", "v2-09-helpers",
    "v2-10-last-night", "relabelled-v2-07", "relabelled-v2-10", "v3", "v4", "v5", "v6", "v7", "v8",
    "v9", "v10", "v11", "v12", "v13", "v14", "v15",
  ]
  static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
    return calendar
  }()
  static let study = UUID(earlier: "study")

  static func data(_ name: String, _ kind: String = "json") throws -> Data {
    let url = try #require(
      Bundle.module.url(forResource: name, withExtension: kind, subdirectory: "Samples"))
    return try Data(contentsOf: url)
  }

  static func app(_ name: String) throws -> EarlierApp { try app(data(name)) }

  static func app(_ data: Data) throws -> EarlierApp {
    guard case .app(let app) = EarlierReading(data) else {
      throw Unreadable()
    }
    return app
  }
  struct Unreadable: Error {}

  /// A sample with something changed in it.
  static func changed(_ name: String, _ change: (inout [String: Any]) -> Void) throws -> EarlierApp
  {
    var object = try #require(
      try JSONSerialization.jsonObject(with: data(name)) as? [String: Any])
    change(&object)
    return try app(try JSONSerialization.data(withJSONObject: object))
  }

  static func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar.date(
      from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))
      ?? .distantPast
  }

  /// What locks from now on, with the change each had waiting for the morning: bed at 11 pm, and
  /// more minutes before it from version 3 and after it from version 4.
  static func hours(_ name: String) -> UsualHours.Hours {
    switch version(name) {
    case ..<2: .init(lock: TimeOfDay(22, 30), unlock: TimeOfDay(7))
    case ..<2.08: .init(lock: TimeOfDay(23), unlock: TimeOfDay(7))
    case ..<3: .init(lock: TimeOfDay(22, 45), unlock: TimeOfDay(7))
    case ..<4: .init(lock: TimeOfDay(22, 30), unlock: TimeOfDay(7))
    default: .init(lock: TimeOfDay(22, 30), unlock: TimeOfDay(7, 20))
    }
  }

  /// How far each sample has got: 2.08 for "v2-08-gap", 9 for "v9".
  static func version(_ name: String) -> Double {
    let parts = name.replacing("relabelled-", with: "").dropFirst().split(separator: "-")
    return (Double(parts[0]) ?? 0) + (parts.count > 1 ? (Double(parts[1]) ?? 0) / 100 : 0)
  }
}
