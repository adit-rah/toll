import Foundation
import Promises

/// What a tap on a notification asks for, from what the notification carried.
public enum NotificationTap {
  /// `button` is the number of the button that was tapped, and nil for the notification itself, which
  /// opens its page. Nil when there's nothing to do, such as for one that was swiped away.
  public static func command(button: Int?, opens: String?, commands: [Data]) -> AppCommand? {
    guard let button else { return opens.map { .open(PageID($0)) } }
    guard commands.indices.contains(button) else { return nil }
    return try? JSONDecoder().decode(AppCommand.self, from: commands[button])
  }
}

extension AppCommand {
  public var opensAPage: Bool {
    if case .open = self { true } else { false }
  }
}
