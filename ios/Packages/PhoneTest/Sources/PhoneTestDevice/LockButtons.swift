#if os(iOS)
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI

  /// The buttons of the questions that lock apps.
  struct LockButtons: View {
    let question: Question
    let model: TestModel
    @State private var removed: (how: String, install: String)?

    var body: some View {
      switch question {
      case .widget:
        Button("A tap did nothing") { model.note("widget.nothing") }
        Button("A tap was slower than 2 seconds") { model.note("widget.slow") }
      case .five:
        Button("Unlock for 5 minutes") { start { try TestLock.unlockForFiveMinutes() } }
      case .update:
        Button("Lock for 15 minutes") { start { try TestLock.lock(.update) } }
      case .refresh, .app:
        lockButton
      case .delete: delete
      case .calls:
        lockButton
        Button("The phone call rang") { model.note("calls.phone", ["rang": "1"]) }
        Button("The phone call didn't ring") { model.note("calls.phone", ["rang": "0"]) }
        Button("The chat call rang") { model.note("calls.chat", ["did": "rang"]) }
        Button("Only a notification came") { model.note("calls.chat", ["did": "notification"]) }
        Button("Nothing came") { model.note("calls.chat", ["did": "nothing"]) }
      default: EmptyView()
      }
      Button("End all test locks") { model.endAll() }
        // The Keychain is another process, so it isn't asked while the page draws.
        .task {
          if question == .delete { removed = await Task.detached { Deleted.mark }.value }
        }
    }

    private var lockButton: some View {
      Button("Lock for 15 minutes") { start { try TestLock.lock() } }
    }

    @ViewBuilder private var delete: some View {
      // Asked only once the app has been installed again, which is after it was removed.
      if let mark = removed, mark.install != Phone.install {
        Text("Did your apps open after you removed this app?")
        Button("Yes, they opened") { answer(mark.how, opened: true) }
        Button("No, they stayed locked") { answer(mark.how, opened: false) }
      }
      Text(
        "Deleted or offloaded, the app can't end this lock itself. iPhone is expected to open the "
          + "apps. If it doesn't, install the app again and open it, or turn off its Screen Time "
          + "access in Settings, Screen Time.")
      Button("Lock, I'm going to delete it") { remove("delete") }
      Button("Lock, I'm going to offload it") { remove("offload") }
      Text("Share your results first: deleting takes them with it.")
    }

    /// Nothing locks without the timer that ends it.
    private func start(_ work: () throws -> Void) {
      guard Phone.extensions.contains(.monitor) else {
        model.said = "This build has no lock timer, so nothing was locked."
        return
      }
      guard TestLock.hasChoice else {
        model.said = "Choose apps first."
        return
      }
      do {
        try work()
        model.said = "Started. It ends by itself within 15 minutes."
      } catch {
        model.said = error.localizedDescription
      }
    }

    private func remove(_ how: String) {
      start { try TestLock.lock() }
      guard TestLock.isLocked else { return }
      Deleted.mark = (how, Phone.install)
      model.said = "Locked. Remove the app now."
    }

    private func answer(_ how: String, opened: Bool) {
      model.note("delete.answer", ["how": how, "opened": opened ? "1" : "0"])
      Deleted.mark = nil
      removed = nil
      TestLock.endAll()
    }
  }
#endif
