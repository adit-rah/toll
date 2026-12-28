import AppIntents
import AppRootOnPhone
import WidgetsDevice

/// The widgets' buttons run here, in the app, and so do the alarm's.
struct AppIntentsInPackages: AppIntentsPackage {
  static var includedPackages: [any AppIntentsPackage.Type] {
    [WidgetsIntents.self, LaunchIntents.self]
  }
}
