import Foundation
import Promises
import Words

/// What's said outside the app that no message says.
public struct WidgetWords: WordBook {
  public let name: AppName
  public init(name: AppName) { self.name = name }

  /// The Control Center button for someone awake at night.
  public var cantSleep: Phrase { Phrase("Can’t sleep") }

  /// When the lock couldn't be asked.
  public var openToCheck: Phrase { Phrase("Open \(name) to check.") }

  public func appsAreLocked(_ apps: Int, until time: TimeOfDay) -> Phrase {
    Phrase(
      "\(Format.apps(apps)) \(apps == 1 ? "is" : "are") locked until \(Format.time(time)).")
  }

  public var lines: [Line] {
    let late = TimeOfDay(22, 30)
    return [
      Line(cantSleep, .button), Line(openToCheck, .text),
      Line(appsAreLocked(1, until: late), .text),
      Line(appsAreLocked(50, until: late), .text),
    ]
  }
}
