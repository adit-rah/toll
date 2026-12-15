import TollUI
import UIKit

@MainActor
public final class TollAppDelegate: NSObject, UIApplicationDelegate {
  public let model = AppModel()

  public func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    // TollUI reads the window through this, since the widget extension links it too (D159).
    AppWindow.key = {
      let windows = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
        .flatMap(\.windows)
      return windows.first(where: \.isKeyWindow) ?? windows.first
    }
    model.start()
    // A new time zone or clock while Dusk runs hands the widget a new timeline (D159).
    model.watchClockForLockScreen()
    return true
  }
}
