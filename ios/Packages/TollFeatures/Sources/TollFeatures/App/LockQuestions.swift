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
    screenTimeNow: {
      await MainActor.run {
        switch AuthorizationCenter.shared.authorizationStatus {
        case .approved: true
        case .denied: false
        default: nil
        }
      }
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
    guard let top = await whoeverIsOnTop() else { return nil }
    return await withCheckedContinuation { (waiting: CheckedContinuation<AppChoice?, Never>) in
      let host = UIHostingController<AppPicker?>(rootView: nil)
      // "Done" tapped twice answers once: a second answer would stop the app.
      var isAnswered = false
      func answer(_ apps: AppChoice?) {
        guard !isAnswered else { return }
        isAnswered = true
        waiting.resume(returning: apps)
      }
      host.rootView = AppPicker(chosen: chosen) { [weak host] chosen in
        host?.dismiss(animated: true)
        answer(chosen.map { AppChoice($0) })
      }
      top.present(host, animated: true)
      // iPhone didn't show it. Unanswered, the page would wait for good.
      if host.presentingViewController == nil { answer(nil) }
    }
  }

  /// Nothing can be shown on a page that's still arriving or leaving, so that's waited for.
  @MainActor private static func whoeverIsOnTop() async -> UIViewController? {
    var top: UIViewController?
    for _ in 0..<40 {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      top = scenes.compactMap { $0.keyWindow?.rootViewController }.first
      while let shown = top?.presentedViewController { top = shown }
      let isActive = scenes.contains { $0.activationState == .foregroundActive }
      if isActive, let top, !top.isBeingDismissed, !top.isBeingPresented { return top }
      try? await Task.sleep(for: .milliseconds(50))
    }
    return top
  }
}
