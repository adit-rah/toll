import BackgroundTasks
import UIKit

@MainActor
public final class TollAppDelegate: NSObject, UIApplicationDelegate {
  public let model = AppModel()

  public func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    #if DEBUG
      if DemoScenario.current != nil {
        model.start()
        return true
      }
    #endif
    // The model isn't started: it would read the earlier version's files and write them back. A
    // refresh it asked iOS for has no one to run it now.
    BGTaskScheduler.shared.cancelAllTaskRequests()
    return true
  }
}
