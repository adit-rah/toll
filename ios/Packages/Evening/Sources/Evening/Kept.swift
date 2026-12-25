import Foundation
import Promises
import SavedFiles

/// What's kept of an evening, in one file.
public struct EveningKept: Codable, Sendable, Equatable {
  var tonight: FreeChange?
  /// The last night they said how free time went, so it isn't asked again.
  var answered: Night?
  /// Whether it was time well spent, by night. A couple of weeks, for looking back.
  var spent: [Spent] = []
  var neverAsk = false
  /// When free time usually was, each time that changed, oldest first. The plan only says how it is
  /// now, and looking back needs how it was.
  var usual: [Usual] = []
  /// What they changed on nights before tonight's.
  var past: [FreeChange] = []

  public init() {}

  public static let file = "evening.json"

  struct Usual: Codable, Sendable, Equatable {
    /// The first evening it held.
    let since: Night
    var week: Hours?
    var weekend: Hours?
  }

  struct Hours: Codable, Sendable, Equatable {
    let from: TimeOfDay
    let to: TimeOfDay
  }

  func change(on night: Night) -> FreeChange? {
    tonight?.night == night ? tonight : past.last { $0.night == night }
  }

  struct Spent: Codable, Sendable, Equatable {
    let night: Night
    let well: Bool
  }

  /// What they've changed about one night's free time. The usual times are the plan's.
  struct FreeChange: Codable, Sendable, Equatable {
    let night: Night
    var added = 0
    var ended: Date?
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    tonight = try c.decodeIfPresent(FreeChange.self, forKey: .tonight)
    answered = try c.decodeIfPresent(Night.self, forKey: .answered)
    spent = try c.decodeIfPresent([Spent].self, forKey: .spent) ?? []
    neverAsk = try c.decodeIfPresent(Bool.self, forKey: .neverAsk) ?? false
    usual = try c.decodeIfPresent([Usual].self, forKey: .usual) ?? []
    past = try c.decodeIfPresent([FreeChange].self, forKey: .past) ?? []
  }
}
