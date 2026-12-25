import Foundation
import Testing

/// One worked example: numbers and times in, the result it should give out.
struct Case: Decodable, Sendable, CustomTestStringConvertible {
  let number: Int
  let name: String
  let kind: String
  let out: String
  /// The result the old rules gave. The plan must not give it.
  let fault: Bool
  let `in`: Input

  var testDescription: String { name }

  struct Person: Decodable, Sendable {
    var asleep: Int
    var wake: Int
    var weekendAsleep: Int?
    var weekendWake: Int?
    var answers: [String]
    var coffee: String
    var outside: Bool
    var day: Bool
    var easy: Bool
    var own: [String: Int]
  }

  struct Nights: Decodable, Sendable {
    var weekend: Bool
    var asleep: Int
    var wake: Int
    var count: Int
  }

  struct Wanted: Decodable, Sendable {
    var at: Int
    var name: String
  }

  struct Input: Decodable, Sendable {
    var person: Person?
    var weekend: Bool?
    var shift: Int?
    var lock: Int?
    var first: Int?
    var lastEnd: Int?
    var forward: Bool?
    var date: [Int]?
    var zone: String?
    var phone: String?
    var instants: [Int]?
    var wanted: AnyWanted?
    var nights: AnyNights?
    var asleep: Int?
    var wake: Int?
    var answers: [String]?
    var liesAwake: Bool?
    var sleep: Int?
    var weeks: Int?
    var follows: Double?
    var yes: Bool?
    var data: Bool?
    var stayed: Int?
  }

  enum AnyWanted: Decodable, Sendable {
    case reminders([Wanted])
    case changes([String])
    init(from decoder: any Decoder) throws {
      let c = try decoder.singleValueContainer()
      if let names = try? c.decode([String].self) {
        self = .changes(names)
      } else {
        self = .reminders(try c.decode([Wanted].self))
      }
    }
  }

  enum AnyNights: Decodable, Sendable {
    case count(Int)
    case groups([Nights])
    init(from decoder: any Decoder) throws {
      let c = try decoder.singleValueContainer()
      if let count = try? c.decode(Int.self) {
        self = .count(count)
      } else {
        self = .groups(try c.decode([Nights].self))
      }
    }
  }

  static let all: [Case] = {
    guard
      let url = Bundle.module.url(
        forResource: "cases", withExtension: "json", subdirectory: "Fixtures"),
      let data = try? Data(contentsOf: url),
      let cases = try? JSONDecoder().decode([Case].self, from: data)
    else { return [] }
    return cases
  }()
}
