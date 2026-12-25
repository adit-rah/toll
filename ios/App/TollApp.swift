import LockInApp
import SwiftUI
import TollFeatures

@main
struct TollApp: App {
  @UIApplicationDelegateAdaptor(TollAppDelegate.self) private var delegate
  @Environment(\.scenePhase) private var phase
  private let lock = LockHere.app(phone: nil)

  var body: some Scene {
    WindowGroup {
      RootView(model: delegate.model, lock: AnyView(LockPage(lock: lock)))
    }
    .onChange(of: phase, initial: true) { _, phase in
      if phase == .active { Task { await lock.look() } }
    }
  }
}
