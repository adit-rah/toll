import Foundation
import Promises

/// The words on the screen iPhone draws over a locked app. The program that gives them to iPhone may be
/// able to read nothing: `status` is then nil, and what's left is true of any locked app. It's here and
/// not with the pages, because that program loads none of them.
public struct LockedAppScreen: Sendable, Equatable {
  public let title: String
  public let detail: String
  public let main: Button
  public let second: Button?
  /// The second button's own menu, three at most. "Cancel" is iPhone's. Whoever hears the tap is told
  /// only its place: "It's urgent" is first, and second is "I need 5 minutes" unless none are left.
  public let menu: [Button]

  public enum Button: Sendable, Equatable, CaseIterable {
    case keepLocked, unlock, imUp, urgent, fiveMinutes, cantSleep

    public var words: String {
      switch self {
      case .keepLocked: "Keep it locked"
      case .unlock: "Unlock my apps"
      case .imUp: "I’m up"
      case .urgent: "It’s urgent"
      case .fiveMinutes: "I need 5 minutes"
      case .cantSleep: "I can’t sleep"
      }
    }
  }

  /// - Parameters:
  ///   - app: Its name, when iPhone gives it. A website or a whole group has none.
  ///   - isLarge: The largest text, which leaves room for one short line.
  ///   - time: Writes a clock time the way the rest of the app does.
  public static func of(
    _ status: LockStatus?, app: String?, at now: Date,
    isLarge: Bool = false, time: (Date) -> String
  ) -> LockedAppScreen {
    let name = app.flatMap { $0.isEmpty ? nil : $0 } ?? "This app"
    let title = "\(name) is locked"
    let calls = "Phone calls still work."
    let any = LockedAppScreen(
      title: title, detail: calls, main: .keepLocked, second: .unlock, menu: [.urgent])
    guard let status else { return any }

    switch status.state {
    case .overdue:
      return LockedAppScreen(
        title: "\(name) should be unlocked", detail: "You can unlock it here.", main: .unlock,
        second: nil, menu: [])
    case .locked(let locked):
      guard let unlock = status.span?.unlock, unlock > now, status.apps > 0 else { return any }
      let until = "It unlocks at \(time(unlock))."
      let isNight = status.daytime.allSatisfy { $0.until < unlock }
      let help: [Button] = isNight ? [.cantSleep] : []
      let five: [Button] = status.unlocksLeft == 0 ? [] : [.fiveMinutes]
      return LockedAppScreen(
        title: title,
        detail: isLarge ? until : "\(until)\n\(calls)", main: .keepLocked,
        second: locked.morning ? .imUp : .unlock,
        menu: locked.morning ? [] : [.urgent] + five + help)
    case .notSetUp, .broken, .open, .skipped, .paused, .away, .due, .waiting, .unlocked:
      // iPhone may draw this late, when a wait is long over, so it promises nothing.
      return any
    }
  }
}
