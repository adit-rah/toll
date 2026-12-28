import PlainPages
import SwiftUI

/// The app opened, and what its pages are made of can't be read: another program may hold the file.
/// Nothing is unlocked because of that. The page has its own way to ask, and leaves when it's read.
struct StuckPage: View {
  @State private var app: BareApp

  init(tryAgain: @escaping () -> Void) {
    _app = State(initialValue: .stuck(again: tryAgain))
  }

  var body: some View { PlainPage(app) }
}
