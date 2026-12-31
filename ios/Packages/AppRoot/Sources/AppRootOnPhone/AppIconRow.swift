import FamilyControls
import LockInApp
import Pages
import Promises
import Stage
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
      ForEach(one, id: \.self) { Label($0).icon(size) }
      ForEach(groups, id: \.self) { Label($0).icon(size) }
      ForEach(sites, id: \.self) { Label($0).icon(size) }
    }
    .frame(minHeight: size)
    .onChange(of: apps, initial: true) { chosen = apps.read() }
  }
}

/// Every one of them in a row, with the name iPhone has for it.
struct AppRows: View {
  let apps: AppsOf
  let look: AppRowLook
  @State private var chosen: FamilyActivitySelection?

  var body: some View {
    let one = Array(chosen?.applicationTokens ?? [])
    let groups = Array(chosen?.categoryTokens ?? [])
    let sites = Array(chosen?.webDomainTokens ?? [])
    VStack(spacing: 0) {
      if case .alwaysOpen(let none, _) = apps, chosen != nil, one.isEmpty, groups.isEmpty,
        sites.isEmpty
      {
        look.none(none)
      }
      ForEach(Array(one.enumerated()), id: \.element) { row($0, Label($1)) }
      ForEach(Array(groups.enumerated()), id: \.element) { row(one.count + $0, Label($1)) }
      ForEach(Array(sites.enumerated()), id: \.element) {
        row(one.count + groups.count + $0, Label($1))
      }
    }
    .onChange(of: apps, initial: true) { chosen = apps.read() }
  }

  private func row(_ index: Int, _ app: some View) -> some View {
    look.row(
      index, icon: app.icon(AppRowLook.icon),
      name: app.labelStyle(.titleOnly))
  }
}

extension AppsOf {
  fileprivate func read() -> FamilyActivitySelection {
    if case .chosen(let choice) = self { return choice.forPicker }
    let book = LockHere.app(phone: nil).book
    if case .alwaysOpen = self { return AppChoice(data: book.nightChoice.keptOpen).forPicker }
    if case .daytime(let id) = self, let own = book.daytimeChoices.first(where: { $0.id == id }) {
      return own.apps.forPicker
    }
    return book.nightChoice.forPicker
  }
}

/// iPhone draws each of them about this large, and only scaling makes it larger.
private let drawnIcon = 28.0

extension View {
  /// Of iPhone's own label of an app.
  fileprivate func icon(_ size: Double) -> some View {
    labelStyle(.iconOnly).scaleEffect(size / drawnIcon).frame(width: size, height: size)
  }
}
