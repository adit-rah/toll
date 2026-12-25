import Promises
import StandIns
import SwiftUI

/// Sends the lock's commands to the stand-in and shows its answers. Leaving forgets them.
struct LockTrial: View {
  let timeZone: String
  let now: @Sendable () -> Date
  @State private var lock: StandInLock
  @State private var answer = ""

  init(timeZone: String, now: @escaping @Sendable () -> Date) {
    self.timeZone = timeZone
    self.now = now
    var person = People.losesTrack
    person.timeZone = timeZone
    _lock = State(initialValue: StandInLock(person))
  }

  var body: some View {
    TimelineView(.periodic(from: now(), by: 1)) { _ in
      let status = lock.status(at: now())
      List {
        Section("Now") {
          Text(words(status.state))
          if let span = status.span {
            Text("Locks \(clock(span.lock)), unlocks \(clock(span.unlock))")
          }
          if let left = status.unlocksLeft { Text("5-minute unlocks left this week: \(left)") }
        }
        Section("Try") {
          Button("Lock now") { send(.lockNow(from: .app)) }
          Button("Unlock for 5 minutes") { send(.unlock(.fiveMinutes)) }
          Button("Lock again") { send(.lockAgain) }
          Button("Skip tonight") { send(.skipTonight) }
          Button("Use the usual times tonight") { send(.useUsualTonight) }
        }
        if !answer.isEmpty { Section("Last answer") { Text(answer) } }
        Section { Text("Stand-in lock: no app on this iPhone is locked.") }
      }
    }
    .navigationTitle("Lock")
  }

  private func send(_ command: LockCommand) {
    Task {
      switch await lock.send(command, at: now()) {
      case .done: answer = "Done."
      case .fromMorning: answer = "Kept. It starts when apps next unlock."
      case .refused(let why, _): answer = "Refused: \(why.rawValue)"
      }
    }
  }

  private func clock(_ date: Date) -> String {
    var style = Date.FormatStyle(date: .omitted, time: .shortened)
    style.timeZone = TimeZone(identifier: timeZone) ?? .gmt
    return date.formatted(style)
  }

  private func words(_ state: LockState) -> String {
    switch state {
    case .open: "Unlocked"
    case .locked: "Locked"
    case .waiting(let opens): "Unlocks at \(clock(opens))"
    case .unlocked(_, let again): "Unlocked until \(clock(again))"
    case .skipped: "Skipped tonight"
    case .paused: "Paused"
    default: "Something the stand-in doesn't reach on its own"
    }
  }
}
