import FamilyControls
import LockInApp
import Promises
import SwiftUI

/// The icons of the apps the night locks, which only iPhone can draw. The choice is read once each
/// time the row appears, and no more are drawn than it has room for.
struct NightIcons: View {
  let shown: Int
  @State private var chosen = FamilyActivitySelection()

  var body: some View {
    let apps = Array(chosen.applicationTokens.prefix(shown))
    let groups = Array(chosen.categoryTokens.prefix(shown - apps.count))
    let sites = Array(chosen.webDomainTokens.prefix(shown - apps.count - groups.count))
    HStack(spacing: 4) {
      ForEach(apps, id: \.self) { icon(Label($0)) }
      ForEach(groups, id: \.self) { icon(Label($0)) }
      ForEach(sites, id: \.self) { icon(Label($0)) }
    }
    .frame(minHeight: 28)
    .onAppear { chosen = LockHere.app(phone: nil).book.nightChoice.forPicker }
  }

  private func icon(_ label: some View) -> some View {
    label.labelStyle(.iconOnly).frame(width: 28, height: 28)
  }
}
