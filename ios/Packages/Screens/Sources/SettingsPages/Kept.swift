import Foundation
import Promises

/// What these pages ask for that no other part takes. The app's start carries out the deleting.
public enum SettingsCommand: Codable, Sendable, Equatable {
  public static let part = "settings"

  case deleteEverything
  case tryDeletingAgain
  /// They've read what stays, so it isn't said again.
  case understood
  case turn(MessageSwitch, on: Bool)
  case home(HomeOrder)
  /// The night whose evening they're back for. Nil when they don't know yet, or came back.
  case back(Night?)
  /// A fact corrected by hand, by its name.
  case set(fact: String, KnownValue)
  /// By its name, "sky", or "told." and the question for an answer the plan can't take back, which goes
  /// from `OwnKey.told`.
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

/// What's left of "Delete everything". How it went is the snapshot's `deletion`.
public struct Deleting: Codable, Sendable, Equatable {
  /// The steps of deleting, by the names the saved files have for them.
  public enum Step: String, Codable, Sendable, CaseIterable {
    case locks, box, alarms, notifications, places, tasks, files, choices, keychain, widgets
  }
  public var left: [Step]
  public var canStartAgain: Bool

  public init(left: [Step], canStartAgain: Bool) {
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
