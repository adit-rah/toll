import LockInApp
import SwiftUI
import TollFeatures

@main
struct TollApp: App {
  @UIApplicationDelegateAdaptor(TollAppDelegate.self) private var delegate
  private let lock = LockHere.app(phone: nil)

  var body: some Scene {
    WindowGroup {
      RootView(lock: AnyView(LockPage(lock: lock)))
    }
  }
}
