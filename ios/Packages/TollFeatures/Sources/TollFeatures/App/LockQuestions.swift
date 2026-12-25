import FamilyControls
import LockInApp
import Next
import Promises
import SwiftUI
import UIKit

// The two things setup asks that only whoever loads the lock can ask.
extension LockAsks {
  static let here = LockAsks(
    screenTime: {
      try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
      return await MainActor.run { AuthorizationCenter.shared.authorizationStatus == .approved }
    },
    chooseApps: { await AppPicker.ask() },
    chooseAlwaysOpen: { await AppPicker.askAlwaysOpen() })
}

/// iPhone's own list of apps, opened on what's chosen already.
private struct AppPicker: View {
  @State var chosen: FamilyActivitySelection
  let done: (FamilyActivitySelection?) -> Void

  var body: some View {
    NavigationStack {
      FamilyActivityPicker(selection: $chosen)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { done(nil) } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") { done(chosen) }
          }
        }
    }
    // A swipe would leave the question unanswered.
    .interactiveDismissDisabled()
  }

  @MainActor static func ask() async -> AppChoice? {
    let held = LockHere.app(phone: nil).book.nightChoice.forPicker
    guard let apps = await show(held), apps.count > 0 else { return nil }
    return apps
  }

  /// The apps that stay open inside a chosen group. The chosen ones are sent back as they were.
  @MainActor static func askAlwaysOpen() async -> AppChoice? {
    let held = LockHere.app(phone: nil).book.nightChoice
    guard let open = await show(AppChoice(data: held.keptOpen).forPicker) else { return nil }
    return AppChoice(held.forPicker, keptOpen: open.forPicker)
  }

  /// What was picked comes back as our own value: Apple's can't be handed between tasks.
  @MainActor private static func show(_ chosen: FamilyActivitySelection) async -> AppChoice? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var top = scenes.compactMap { $0.keyWindow?.rootViewController }.first
    while let shown = top?.presentedViewController { top = shown }
    guard let top else { return nil }
    return await withCheckedContinuation { (waiting: CheckedContinuation<AppChoice?, Never>) in
      let host = UIHostingController<AppPicker?>(rootView: nil)
      host.rootView = AppPicker(chosen: chosen) { [weak host] chosen in
        host?.dismiss(animated: true)
        let apps = chosen.map { AppChoice($0) }
        waiting.resume(returning: apps)
      }
      top.present(host, animated: true)
    }
  }
}
