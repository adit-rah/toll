import Foundation
import Promises

/// What these pages ask for that no other part takes. The app's start carries out the deleting.
public enum SettingsCommand: Codable, Sendable, Equatable {
  public static let part = "settings"

  case deleteEverything
  case tryDeletingAgain
  /// Closes the box another iPhone holds. Never part of deleting everything.
  case closeFriendsFromHere
  /// They've read what stays, so it isn't said again.
  case understood
  case turn(MessageSwitch, on: Bool)
  case home(HomeOrder)
  /// The night whose evening they're back for. Nil when they don't know yet, or came back.
  case back(Night?)
  /// A fact corrected by hand, by its name.
  case set(fact: String, KnownValue)
  case forget(fact: String)
  /// The copy of their nights in iCloud Keychain. Off erases it.
  case copyNights(Bool)
}

public enum KnownValue: Codable, Sendable, Equatable {
  case time(TimeOfDay)
  case yes(Bool)
  case day(Night)
  case sky(SkyPlace)
}

/// Everything that can speak up and be switched off, by the names the messages have for them. The
/// lock's own faults aren't here: they have no switch.
public enum MessageSwitch: String, Codable, Sendable, CaseIterable {
  case reminderBeforeLock, weeklyReview, questionsAboutYourTime, suggestedTimes, cards, planLines
  case friendNotes, friendGoToBed, askAboutTheApp
}

/// The home screen's parts, in the order someone wants them.
public struct HomeOrder: Codable, Sendable, Equatable {
  public enum Part: String, Codable, Sendable, CaseIterable {
    case lastNight, thisWeek, test, tasks, daytimeLock
  }
  public var order: [Part]
  public var hidden: Set<Part>

  public init(order: [Part] = Part.allCases, hidden: Set<Part> = [.daytimeLock]) {
    self.order = order
    self.hidden = hidden
  }

  enum CodingKeys: String, CodingKey { case order, hidden }

  /// A part from a newer version is left out, and one this file has never heard of comes last.
  public init(from decoder: any Decoder) throws {
    let box = try decoder.container(keyedBy: CodingKeys.self)
    func read(_ key: CodingKeys) -> [Part] {
      (try? box.decodeIfPresent([String].self, forKey: key) ?? [])?.compactMap(Part.init) ?? []
    }
    var seen: Set<Part> = []
    order = (read(.order) + Part.allCases).filter { seen.insert($0).inserted }
    hidden = Set(read(.hidden))
  }

  public func encode(to encoder: any Encoder) throws {
    var box = encoder.container(keyedBy: CodingKeys.self)
    try box.encode(order.map(\.rawValue), forKey: .order)
    try box.encode(hidden.map(\.rawValue).sorted(), forKey: .hidden)
  }
}

/// How "Delete everything" stands. Nil in a snapshot when nobody asked.
public struct Deleting: Codable, Sendable, Equatable {
  public enum Ending: String, Codable, Sendable {
    case done, stillGoing
    /// This iPhone is clean, and another one has Friends.
    case heldElsewhere
    /// This iPhone is clean, and iCloud couldn't say whether a box is still there.
    case couldntCheck
  }
  /// The steps of deleting, by the names the saved files have for them.
  public enum Step: String, Codable, Sendable, CaseIterable {
    case locks, box, alarms, notifications, places, tasks, files, choices, keychain, widgets
  }
  public var ending: Ending
  public var left: [Step]
  public var canStartAgain: Bool

  public init(_ ending: Ending, left: [Step] = [], canStartAgain: Bool = true) {
    self.ending = ending
    self.left = left
    self.canStartAgain = canStartAgain
  }
}

extension OwnKey where Value == Deleting {
  public static var deleting: Self { .init("settings.deleting") }
}
extension OwnKey where Value == Set<String> {
  /// The switches that are off, `MessageSwitch` by name.
  public static var switchedOff: Self { .init("settings.off") }
}
extension OwnKey where Value == HomeOrder {
  public static var homeOrder: Self { .init("settings.home") }
}
extension OwnKey where Value == Night {
  /// The evening they said they'd be back for.
  public static var back: Self { .init("settings.back") }
}
extension OwnKey where Value == Bool {
  /// Whether their nights are also in iCloud Keychain. Nil when nothing writes them there.
  public static var nightsCopied: Self { .init("settings.copy") }
}
extension OwnKey where Value == [String: [String]] {
  /// What they told the plan: a question's id, and the answers they gave.
  public static var told: Self { .init("settings.told") }
}
extension OwnKey where Value == [SkyPlace] {
  /// The cities someone can choose from for their sky.
  public static var skies: Self { .init("settings.skies") }
}

extension OwnState {
  /// Keeps what a command changed here, and says whether there was anything to keep. The rest of them
  /// belong to other parts.
  public mutating func keepSettings(_ command: OwnCommand) -> Bool {
    switch command.read(as: SettingsCommand.self, for: SettingsCommand.part) {
    case .home(let order): self[.homeOrder] = order
    case .back(let night): self[.back] = night
    default: return false
    }
    return true
  }
}

public enum Return {
  /// What to send when the day they said has come. Called whenever the app or its widget runs, so
  /// nobody has to remember to say they're back.
  public static func due(_ now: Snapshot) -> [AppCommand] {
    guard now.situation.contains(.away), let back = now.own[.back], now.night >= back else {
      return []
    }
    return Changes.comeBack(now)
  }
}

func own(_ command: SettingsCommand) -> [PageStep] {
  (try? OwnCommand(SettingsCommand.part, command)).map { [.send(.own($0))] } ?? []
}
