import Foundation
import Promises

/// What has been said and how it was answered. Counts only, and it stays on the iPhone. Read
/// tolerantly: a part that can't be read loses only itself, and History+Lost says what that means.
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
  /// What was lost from the file and isn't yet turned into dates.
  public var unsettled: [String]?
  /// The new questions: when each was asked, and whether they said no.
  public var asked: [String: Asked] = [:]
  /// The days of the last week a question was shown, for the weekly limit.
  public var questionDays: [Night] = []

  /// What happened with a new question. Days, not moments, so a change of time zone moves nothing.
  public struct Asked: Codable, Sendable, Equatable {
    public var days: [Night] = []
    /// The first time they said no.
    public var no: Night?

    public init(days: [Night] = [], no: Night? = nil) {
      self.days = days
      self.no = no
    }
  }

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

  private enum CodingKeys: String, CodingKey, CaseIterable {
    case started, kinds, sent, today, answeredQuestions, skipsInARow, questionsQuietUntil
    case quietUntil, off, askYes, usualOpen, friendSound, faultTold, gifts, held, unsettled
    case asked, questionDays
  }

  public init(from decoder: any Decoder) throws {
    let box = try decoder.container(keyedBy: CodingKeys.self)
    var damaged: Set<String> = []
    // A field that isn't there is from an earlier version, and lost nothing.
    func read<T: Decodable>(_ key: CodingKeys) -> T? {
      do { return try box.decodeIfPresent(T.self, forKey: key) } catch {
        damaged.insert(key.rawValue)
        return nil
      }
    }
    started = read(.started)
    // One entry that can't be read loses only itself.
    let counts: [String: Readable<Kind>] = read(.kinds) ?? [:]
    kinds = counts.compactMapValues(\.value)
    let lines: [Readable<Sent>] = read(.sent) ?? []
    sent = lines.compactMap(\.value)
    let presents: [Readable<Gift>] = read(.gifts) ?? []
    gifts = presents.compactMap(\.value)
    today = read(.today)
    answeredQuestions = read(.answeredQuestions) ?? []
    held = read(.held) ?? [:]
    skipsInARow = read(.skipsInARow) ?? 0
    questionsQuietUntil = read(.questionsQuietUntil)
    quietUntil = read(.quietUntil)
    let switches: [String] = read(.off) ?? []
    off = Set(switches.compactMap(Recipe.OffSwitch.init))
    askYes = read(.askYes)
    usualOpen = read(.usualOpen)
    friendSound = read(.friendSound) ?? true
    faultTold = read(.faultTold) ?? false
    unsettled = read(.unsettled)
    let questions: [String: Readable<Asked>] = read(.asked) ?? [:]
    asked = questions.compactMapValues(\.value)
    questionDays = read(.questionDays) ?? []

    if off.count < Set(switches).count { damaged.insert(CodingKeys.off.rawValue) }
    if sent.count < lines.count { damaged.insert(CodingKeys.sent.rawValue) }
    if gifts.count < presents.count { damaged.insert(CodingKeys.gifts.rawValue) }
    for (id, kind) in counts where kind.value == nil {
      damaged.insert(CodingKeys.kinds.rawValue)
      stop(id)
    }
    func broke(_ key: CodingKeys) -> Bool { damaged.contains(key.rawValue) }
    // Which messages they stopped can't be told, so all of them.
    if broke(.off) || broke(.kinds) && counts.isEmpty { stopEverything() }
    if broke(.answeredQuestions) { forgetAnswers() }
    // Whether they said no can't be told, so it isn't asked again.
    if broke(.asked) { answeredQuestions.formUnion(AskingOrder.all) }
    for (id, one) in questions where one.value == nil {
      damaged.insert(CodingKeys.asked.rawValue)
      answeredQuestions.insert(id)
    }
    if broke(.friendSound) { friendSound = false }
    if broke(.held) || broke(.sent) || broke(.today) || broke(.unsettled) { note(.day) }
    if broke(.quietUntil) || broke(.unsettled) { note(.day, .quiet) }
    if broke(.questionsQuietUntil) || broke(.skipsInARow) { note(.questions) }
    if broke(.started) { note(.started) }
    // How many this week can't be told, so none for a week.
    if broke(.questionDays) { note(.questions) }
  }
}

/// Reads as nil instead of failing the list it's in.
private struct Readable<Value: Decodable>: Decodable {
  let value: Value?
  init(from decoder: any Decoder) throws { value = try? Value(from: decoder) }
}
