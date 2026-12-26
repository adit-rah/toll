import AppIntents
import WidgetsDevice

/// The widgets' buttons run here, in the app.
struct AppIntentsInPackages: AppIntentsPackage {
  static var includedPackages: [any AppIntentsPackage.Type] { [WidgetsIntents.self] }
}
