import Foundation
import Promises
import Testing

@testable import Messages

/// "Send fewer", as an answer to a held notification.
struct FewerTests {
  private static let evening = rich(.init(18, 0))

  private static func started() -> Messenger {
    var history = History()
    history.started = Night(year: 2026, month: 11, day: 1)
    return messenger(history)
  }

  private static func reminders(_ asks: Messenger) -> [Planned] {
    asks.notifications(for: evening).filter { $0.message.message.id == "lock-reminder" }
  }

  @Test func halfAsOftenThenNotAtAll() async {
    let asks = Self.started()
    let usual = Self.reminders(asks)
    #expect(usual.count >= 6)
    let button = usual.first?.fewer
    #expect(button?.label.text == "Send fewer")
    #expect(button?.command == .answer(message: "lock-reminder", .fewer))

    await asks.answered("lock-reminder", .fewer, at: Self.evening.now)
    let halved = Self.reminders(asks)
    #expect(!halved.isEmpty && halved.count <= (usual.count + 1) / 2, "\(halved.count)")
    for (one, next) in zip(halved, halved.dropFirst()) {
      #expect(next.at.timeIntervalSince(one.at) > 1.5 * 86_400)
    }

    await asks.answered("lock-reminder", .fewer, at: Self.evening.now)
    #expect(Self.reminders(asks).isEmpty)
    #expect(asks.history.stopped == ["lock-reminder"])
  }

  @Test func turningItsSwitchOnAgainUndoesIt() async {
    let asks = Self.started()
    let usual = Self.reminders(asks).count
    await asks.answered("lock-reminder", .fewer, at: Self.evening.now)
    await asks.answered("lock-reminder", .fewer, at: Self.evening.now)
    asks.update { $0.turn(.reminderBeforeLock, on: false) }
    #expect(Self.reminders(asks).isEmpty)
    asks.update { $0.turn(.reminderBeforeLock, on: true) }
    #expect(Self.reminders(asks).count == usual)
  }

  /// A friend's note carries their name in its id, and counts as the one kind.
  @Test func oneFriendsNoteCountsForTheKind() async {
    let asks = Self.started()
    await asks.answered("go-to-bed.someone", .fewer, at: Self.evening.now)
    await asks.answered("go-to-bed.another", .fewer, at: Self.evening.now)
    #expect(asks.history.stopped == ["go-to-bed"])
    asks.update { $0.turn(.friendNotes, on: true) }
    #expect(asks.history.stopped.isEmpty)
  }

  @Test(arguments: ["cannot-lock", "not-checked", "locked-late", "sleepy-by-day"])
  func faultsAndTheDrivingWarningTakeNoNotice(_ id: String) async {
    let asks = Self.started()
    await asks.answered(id, .fewer, at: Self.evening.now)
    await asks.answered(id, .fewer, at: Self.evening.now)
    #expect(asks.history.kinds[id] == nil)
  }

  @Test func theyCarryNoButtonForIt() {
    for topic in [Message.Topic.lockFault, .driving] {
      #expect(!Messenger.takesFewer([topic]))
    }
  }

  @Test func aFileFromBeforeItStillReads() throws {
    let old = #"{"kinds":{"lock-reminder":{"shown":3,"done":1,"ignored":2,"noes":0}}}"#
    let history = try JSONDecoder().decode(History.self, from: Data(old.utf8))
    #expect(history.kinds["lock-reminder"]?.shown == 3)
  }
}
