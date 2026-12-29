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
  /// How long free time was, by night. Three weeks, which is what looking back says.
  var evenings: [FreeEvening] = []
  var neverAsk = false
  /// When they last said they were outside.
  var outside: Date?
  var tasks: [TomorrowsTask] = []
  /// Where each task with a time is in iPhone's Reminders.
  var reminders: [UUID: String] = [:]

  public init() {}

  public static let file = "evening.json"

  struct Spent: Codable, Sendable, Equatable {
    let night: Night
    let well: Bool
  }

  struct FreeEvening: Codable, Sendable, Equatable {
    let night: Night
    /// Where the plan had it start and end.
    var from: Date
    var to: Date
    var ended: Date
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
    evenings = try c.decodeIfPresent([FreeEvening].self, forKey: .evenings) ?? []
    neverAsk = try c.decodeIfPresent(Bool.self, forKey: .neverAsk) ?? false
    outside = try c.decodeIfPresent(Date.self, forKey: .outside)
    tasks = try c.decodeIfPresent([TomorrowsTask].self, forKey: .tasks) ?? []
    reminders = try c.decodeIfPresent([UUID: String].self, forKey: .reminders) ?? [:]
  }
}
