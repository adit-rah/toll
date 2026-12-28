import AppRootOnPhone
import LockInApp
import SwiftUI

/// Before anything of the app is made: whatever stops it after this was noted.
@main enum Main {
  @MainActor static func main() {
    Launch.begin()
    TollApp.main()
  }
}

struct TollApp: App {
  @UIApplicationDelegateAdaptor(TollAppDelegate.self) private var delegate
  /// Made when a page first asks for it, which the bare page never does.
  private static let lock = LockHere.app(phone: nil)

  var body: some Scene {
    WindowGroup {
      RootView { AnyView(LockPage(lock: Self.lock)) }
    }
    // The name `BackgroundWake` asks under, and the one in Info.plist.
    .backgroundTask(.appRefresh("app.refresh")) { await Launch.woken() }
  }
}
