import AppIntents
import SwiftUI
import WidgetKit
import WidgetsDevice

/// The widgets' extension. Everything it shows is in the Widgets package.
@main
struct EveningWidgets: WidgetBundle {
  var body: some Widget {
    EveningWidget()
    FriendsWidget()
    LockNowControl()
    CantSleepControl()
  }
}

struct EveningWidgetsIntents: AppIntentsPackage {
  static var includedPackages: [any AppIntentsPackage.Type] { [WidgetsIntents.self] }
}
