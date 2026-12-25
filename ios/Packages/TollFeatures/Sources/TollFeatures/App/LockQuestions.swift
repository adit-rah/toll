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
    chooseApps: { await AppPicker.ask() })
}

/// iPhone's own list of apps, opened on what's chosen already.
private struct AppPicker: View {
  @State var chosen: FamilyActivitySelection
  let done: (AppChoice?) -> Void

  var body: some View {
    NavigationStack {
      FamilyActivityPicker(selection: $chosen)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { done(nil) } }
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") {
              let apps = AppChoice(chosen)
              done(apps.count > 0 ? apps : nil)
            }
          }
        }
    }
    // A swipe would leave the question unanswered.
    .interactiveDismissDisabled()
  }

  @MainActor static func ask() async -> AppChoice? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var top = scenes.compactMap { $0.keyWindow?.rootViewController }.first
    while let shown = top?.presentedViewController { top = shown }
    guard let top else { return nil }
    let held = LockHere.app(phone: nil).book.nightChoice.forPicker
    return await withCheckedContinuation { waiting in
      let host = UIHostingController<AppPicker?>(rootView: nil)
      host.rootView = AppPicker(chosen: held) { [weak host] apps in
        host?.dismiss(animated: true)
        waiting.resume(returning: apps)
      }
      top.present(host, animated: true)
    }
  }
}
