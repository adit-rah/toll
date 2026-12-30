import FamilyControls
import LockInApp
import Promises
import RunningApp
import StartDevice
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
      // A thread of its own: iPhone may take a while to say, and the first page is on its way.
      await withCheckedContinuation { said in
        DispatchQueue(label: "Screen Time's answer", qos: .userInitiated).async {
          switch AuthorizationCenter.shared.authorizationStatus {
          case .approved: said.resume(returning: true)
          case .denied: said.resume(returning: false)
          default: said.resume(returning: nil)
          }
        }
      }
    },
    chooseApps: { await AppPicker.ask() },
    chooseAlwaysOpen: { await AppPicker.askAlwaysOpen() },
    chooseDaytimeApps: { await AppPicker.ask(for: $0) })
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

  /// A daytime lock's own, or else the night's, which are what it locks until it has some.
  @MainActor static func ask(for daytime: UUID) async -> AppChoice? {
    let book = LockHere.app(phone: nil).book
    let held = book.daytimeChoices.first { $0.id == daytime }?.apps ?? book.nightChoice
    guard let apps = await show(held.forPicker), apps.count > 0 else { return nil }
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
    await AppleSheet.ask { answer in
      let host = UIHostingController<AppPicker?>(rootView: nil)
      host.rootView = AppPicker(chosen: chosen) { [weak host] chosen in
        host?.dismiss(animated: true)
        answer(chosen.map { AppChoice($0) })
      }
      return host
    }
  }
}
