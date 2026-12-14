import SwiftUI
import WidgetKit

/// The Lock Screen (D159): the widget that says when apps lock and open, and the pause's Live
/// Activity. Both read only what the App Group holds, through TollCore, and make no request.
@main
struct DuskWidgets: WidgetBundle {
  var body: some Widget {
    TonightWidget()
    PauseLiveActivity()
  }
}
