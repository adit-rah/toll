#if os(iOS)
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI

  /// The buttons of the questions that lock apps.
  struct LockButtons: View {
    let question: Question
    let model: TestModel

    var body: some View {
      switch question {
      case .widget:
        Button("A tap did nothing") { model.note("widget.nothing") }
        Button("A tap was slower than 2 seconds") { model.note("widget.slow") }
        unlock
      case .five:
        Button("Lock the apps") { lock() }
        Button("Unlock for 5 minutes") { start { try TestLock.unlockForFiveMinutes() } }
        unlock
      case .update:
        Button("Lock for 20 minutes") { start { try TestLock.lock(minutes: 20) } }
        Button("Lock for 1 hour") { start { try TestLock.lock(minutes: 60) } }
        unlock
      case .refresh, .app:
        Button("Lock the apps") { lock() }
        unlock
      case .delete: delete
      case .calls:
        Button("Lock the apps") { lock() }
        Button("The phone call rang") { model.note("calls.phone", ["rang": "1"]) }
        Button("The phone call didn't ring") { model.note("calls.phone", ["rang": "0"]) }
        Button("The chat call rang") { model.note("calls.chat", ["did": "rang"]) }
        Button("Only a notification came") { model.note("calls.chat", ["did": "notification"]) }
        Button("Nothing came") { model.note("calls.chat", ["did": "nothing"]) }
        unlock
      default: EmptyView()
      }
    }

    @ViewBuilder private var delete: some View {
      // Asked only once the app has been installed again, which is after it was removed.
      if let mark = Deleted.mark, mark.install != Phone.install {
        Text("Did your apps open after you removed this app?")
        Button("Yes, they opened") { answer(mark.how, opened: true) }
        Button("No, they stayed locked") { answer(mark.how, opened: false) }
      }
      Button("Lock, I'm going to delete it") { remove("delete") }
      Button("Lock, I'm going to offload it") { remove("offload") }
      Text("Share your results first: deleting takes them with it.")
      unlock
    }

    private var unlock: some View {
      Button("Unlock and end the test") {
        TestLock.finish(.five)
        TestLock.finish(.update)
        TestLock.unlock()
        model.said = "Unlocked."
      }
    }

    private func lock() {
      TestLock.lock()
      model.said = TestLock.isLocked ? "Locked." : "Nothing locked. Choose apps first."
    }

    private func start(_ work: () throws -> Void) {
      do {
        try work()
        model.said = "Started."
      } catch {
        model.said = "iPhone refused: \(error.localizedDescription)"
      }
    }

    private func remove(_ how: String) {
      lock()
      guard TestLock.isLocked else { return }
      Deleted.mark = (how, Phone.install)
      model.said = "Locked. Remove the app now."
    }

    private func answer(_ how: String, opened: Bool) {
      model.note("delete.answer", ["how": how, "opened": opened ? "1" : "0"])
      Deleted.mark = nil
      TestLock.unlock()
    }
  }
#endif
