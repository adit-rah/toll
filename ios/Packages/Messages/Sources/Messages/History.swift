import Foundation
import Promises

/// What has been said and how it was answered. Counts only, and it stays on the iPhone. Read
/// tolerantly: a part that can't be read starts empty rather than losing the rest.
public struct History: Codable, Sendable, Equatable {
  public static let file = SavedFile(
    "messages.json", holds: "What was said, when, and how it was answered", writer: .messages,
    kept: .days(60))

  public struct Kind: Codable, Sendable, Equatable {
    public var lastShown: Date?
    public var shown = 0
    public var done = 0
    public var ignored = 0
    public var noes = 0
    public var noUntil: Date?
    public var answeredAt: Date?
    /// Times they've said "Send fewer". Optional, so a file from before it still reads.
    public var fewer: Int?
  }

  public struct Sent: Codable, Sendable, Equatable {
    public var id: String
    public var at: Date
    public var slot: Recipe.Slot
    public var asks: Bool
    public var answered: Bool
    public var settled: Bool
  }

  /// The day setup finished.
  public var started: Night?
  public var kinds: [String: Kind] = [:]
  public var sent: [Sent] = []
  /// The card or question shown today: one a day.
  public var today: Today?
  public var answeredQuestions: Set<String> = []
  /// When each message was last answered, or put off.
  public var held: [String: Date] = [:]
  public var skipsInARow = 0
  public var questionsQuietUntil: Date?
  public var quietUntil: Date?
  public var off: Set<Recipe.OffSwitch> = []
  /// When they said yes to being asked about the app.
  public var askYes: Date?
  public var usualOpen: TimeOfDay?
  public var friendSound = true
  /// The lock fault they've already been told about.
  public var faultTold = false
  /// Gifts that haven't been shown yet.
  public var gifts: [Gift] = []

  public struct Gift: Codable, Sendable, Equatable {
    public var friend: Friend
    public var window: String
    /// When its notification is due. Once that passes it has been shown.
    public var at: Date?
  }

  public struct Today: Codable, Sendable, Equatable {
    public var day: Night
    public var id: String
    /// Whether going untouched has been counted.
    public var settled: Bool?
  }

  public init() {}

  private enum Keys: String, CodingKey {
    case started, kinds, sent, today, answeredQuestions, skipsInARow, questionsQuietUntil
    case quietUntil, off, askYes, usualOpen, friendSound, faultTold, gifts, held
  }

  public init(from decoder: any Decoder) throws {
    let box = try decoder.container(keyedBy: Keys.self)
    func read<T: Decodable>(_ key: Keys) -> T? { try? box.decodeIfPresent(T.self, forKey: key) }
    started = read(.started)
    // One entry that can't be read loses only itself.
    kinds = (read(.kinds) as [String: Readable<Kind>]? ?? [:]).compactMapValues(\.value)
    sent = (read(.sent) as [Readable<Sent>]? ?? []).compactMap(\.value)
    gifts = (read(.gifts) as [Readable<Gift>]? ?? []).compactMap(\.value)
    today = read(.today)
    answeredQuestions = read(.answeredQuestions) ?? []
    held = read(.held) ?? [:]
    skipsInARow = read(.skipsInARow) ?? 0
    questionsQuietUntil = read(.questionsQuietUntil)
    quietUntil = read(.quietUntil)
    off = Set((read(.off) as [String]? ?? []).compactMap(Recipe.OffSwitch.init))
    askYes = read(.askYes)
    usualOpen = read(.usualOpen)
    friendSound = read(.friendSound) ?? true
    faultTold = read(.faultTold) ?? false
  }
}

/// Reads as nil instead of failing the list it's in.
private struct Readable<Value: Decodable>: Decodable {
  let value: Value?
  init(from decoder: any Decoder) throws { value = try? Value(from: decoder) }
}
