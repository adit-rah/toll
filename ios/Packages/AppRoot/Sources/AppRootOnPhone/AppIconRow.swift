import FamilyControls
import LockInApp
import Pages
import Promises
import SwiftUI

/// Apps' icons, which only iPhone can draw, under Apple's own names for VoiceOver. The choice is
/// read once each time the row appears, and no more are drawn than it has room for.
struct AppIconRow: View {
  let apps: AppsOf
  let shown: Int
  let size: Double
  let between: Double
  @State private var chosen = FamilyActivitySelection()

  var body: some View {
    let one = Array(chosen.applicationTokens.prefix(shown))
    let groups = Array(chosen.categoryTokens.prefix(shown - one.count))
    let sites = Array(chosen.webDomainTokens.prefix(shown - one.count - groups.count))
    HStack(spacing: between) {
      if case .alwaysOpen(let none, _) = apps, one.isEmpty, groups.isEmpty, sites.isEmpty {
        Text(none.text)
      }
      ForEach(one, id: \.self) { icon(Label($0)) }
      ForEach(groups, id: \.self) { icon(Label($0)) }
      ForEach(sites, id: \.self) { icon(Label($0)) }
    }
    .frame(minHeight: size)
    .onChange(of: apps, initial: true) { chosen = read() }
  }

  private func read() -> FamilyActivitySelection {
    if case .chosen(let choice) = apps { return choice.forPicker }
    let book = LockHere.app(phone: nil).book
    if case .alwaysOpen = apps { return AppChoice(data: book.nightChoice.keptOpen).forPicker }
    if case .daytime(let id) = apps, let own = book.daytimeChoices.first(where: { $0.id == id }) {
      return own.apps.forPicker
    }
    return book.nightChoice.forPicker
  }

  /// iPhone draws each of them about this large, and only scaling makes it larger.
  private static let drawn = 28.0

  private func icon(_ label: some View) -> some View {
    label.labelStyle(.iconOnly).scaleEffect(size / Self.drawn).frame(width: size, height: size)
  }
}
