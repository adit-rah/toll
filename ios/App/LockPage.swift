import FamilyControls
import LockInApp
import Promises
import SwiftUI

/// A plain page to try the real lock on, until its own pages are built. It shows what the lock wrote
/// down, and sends it commands.
struct LockPage: View {
  let lock: LockHere
  @State private var chosen = FamilyActivitySelection()
  @State private var isChoosing = false
  @State private var locks = Date()
  @State private var unlocks = Date()
  @State private var answer = ""

  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { moment in
      let book = lock.book
      let status = lock.status(at: moment.date)
      List {
        Section("Now") {
          Text(verbatim: "\(status.state)").font(.footnote.monospaced())
          if let span = status.span {
            Text("Locks \(span.lock.formatted()), unlocks \(span.unlock.formatted())")
          }
          if let left = status.unlocksLeft { Text("5-minute unlocks left: \(left)") }
          if status.hasNoTimerToLock { Text("Nothing is set to lock these again.") }
          if book.needsApps { Text("Your apps have to be chosen again.") }
          if !answer.isEmpty { Text(answer) }
        }
        Section("Set up") {
          Button("Allow Screen Time") { allow() }
          Button("Choose apps (\(book.nightChoice.count) chosen)") {
            chosen = book.nightChoice.forPicker
            isChoosing = true
          }
          DatePicker("Lock", selection: $locks, displayedComponents: .hourAndMinute)
          DatePicker("Unlock", selection: $unlocks, displayedComponents: .hourAndMinute)
          Button("Use these times every night") { useTimes() }
        }
        Section("Try") {
          Button("Lock now") { send(.lockNow(from: .app)) }
          Button("Undo") { send(.undo(from: .app)) }
          Button("Unlock for 5 minutes") { send(.unlock(.fiveMinutes)) }
          Button("It's urgent") { send(.unlock(.urgent)) }
          Button("Lock again") { send(.lockAgain) }
          Button("End a lock that started early") { send(.endEarlyLock) }
          Button("I'm up") { send(.imUp) }
          Button("Skip tonight") { send(.skipTonight) }
          Button("Use the usual times tonight") { send(.useUsualTonight) }
          Button("Resume") { send(.resume) }
        }
        Section("What it wrote down") {
          Text(LockHere.knowsRestarts ? "Sees restarts" : "Can't see restarts")
          Text(book.timerNames.sorted().joined(separator: "\n")).font(.footnote.monospaced())
          ForEach(Array(book.troubles.suffix(10).enumerated()), id: \.offset) { _, one in
            Text("\(one.at.formatted()) \(one.kind.rawValue) \(one.detail)").font(.footnote)
          }
        }
      }
    }
    .navigationTitle("Lock")
    .familyActivityPicker(isPresented: $isChoosing, selection: $chosen)
    .onChange(of: isChoosing) { _, isOpen in
      let apps = AppChoice(chosen)
      if !isOpen, apps.count > 0 { send(.choose(apps)) }
    }
  }

  private func allow() {
    Task {
      try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
      await lock.look()
    }
  }

  private func useTimes() {
    func time(_ date: Date) -> TimeOfDay {
      let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
      return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
    }
    send(.setUsual(UsualHours(every: .init(lock: time(locks), unlock: time(unlocks)))))
  }

  private func send(_ command: LockCommand) {
    Task {
      switch await lock.send(command, at: Date()) {
      case .done(let status) where status.hasNoTimerToLock:
        answer = "Done, and nothing is set to lock these again. They may lock at any moment."
      case .done: answer = "Done"
      case .fromMorning: answer = "Kept. It starts when apps unlock."
      case .refused(let why, _): answer = "Refused: \(why.rawValue)"
      }
    }
  }
}
