import AppIntents
import WidgetsDevice

/// What can be said to Siri without setting anything up.
struct AppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: LockNowIntent(), phrases: ["Lock my apps with \(.applicationName)"],
      shortTitle: "Lock now", systemImageName: "lock.fill")
  }
}
