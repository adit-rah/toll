import BackgroundTasks
import Next
import TollData
import UIKit

@MainActor
public final class TollAppDelegate: NSObject, UIApplicationDelegate {
  public func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    // A refresh the earlier version asked iOS for has no one to run it now.
    BGTaskScheduler.shared.cancelAllTaskRequests()
    // Nor anyone to hear about the places it watched.
    Task { await PlaceMonitor.shared.stopWatching() }
    NextLaunch.resume()
    return true
  }

  // For the phone test's setup page, which shows what iPhone answers. The token is dropped.
  public func application(
    _ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    NotificationCenter.default.post(name: .init("phonetest.push"), object: nil)
  }

  public func application(
    _ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error
  ) {
    NotificationCenter.default.post(
      name: .init("phonetest.push"), object: nil, userInfo: ["error": error.localizedDescription])
  }
}
