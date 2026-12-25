import BackgroundTasks
import UIKit

@MainActor
public final class TollAppDelegate: NSObject, UIApplicationDelegate {
  public func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    // A refresh the earlier version asked iOS for has no one to run it now.
    BGTaskScheduler.shared.cancelAllTaskRequests()
    return true
  }
}
