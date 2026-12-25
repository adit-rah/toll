import Foundation
import Promises
import Synchronization
import Testing
import WidgetRules

private let lockedNow = LockStatus(
  .locked(.init(since: .distantPast)), span: nil, apps: 6, unlocksLeft: 3, version: 2)
private let openNow = LockStatus(.open, span: nil, apps: 0, unlocksLeft: nil, version: 1)

private final class Sent: Sendable {
  let commands = Mutex<[AppCommand]>([])
  var count: Int { commands.withLock { $0.count } }
}

@Test func twoTapsAtOnceAreSentOnce() async {
  let sent = Sent()
  let tapper = Tapper()
  let send: Tapper.Send = { command in
    sent.commands.withLock { $0.append(command) }
    try? await Task.sleep(for: .milliseconds(20))
    return .init(answer: .done(lockedNow))
  }
  async let first = tapper.tap(
    .lockNow, closed: true, restarted: false, clock: { .now }, send: send)
  async let second = tapper.tap(
    .lockNow, closed: false, restarted: false, clock: { .now }, send: send)
  let counted = await [first, second].compactMap { $0 }
  #expect(sent.count == 1)
  #expect(counted.count == 1)
  #expect(sent.commands.withLock { $0 } == [.lock(.lockNow(from: .widget))])
}

@Test func aTapRightAfterIsTheSameTapAndALaterOneIsNot() async {
  let sent = Sent()
  let tapper = Tapper()
  let send: Tapper.Send = { command in
    sent.commands.withLock { $0.append(command) }
    return .init()
  }
  let start = Date(timeIntervalSince1970: 1_800_000_000)
  for later in [0.0, 1, 30] {
    await tapper.tap(
      .lockNow, closed: false, restarted: false, clock: { start.addingTimeInterval(later) },
      send: send)
  }
  #expect(sent.count == 2)
}

/// A refusal is counted as a refusal, and no values hold what would break the line it's written on.
@Test func whatCameOfATapIsCounted() async {
  let counted = await Tapper().tap(
    .lockNow, closed: true, restarted: true, clock: { .now },
    send: { _ in .init(answer: .refused(.notSetUp, openNow)) })
  #expect(counted?["asked"] == "lockNow")
  #expect(counted?["answer"] == "refused.notSetUp")
  #expect(counted?["locked"] == "0")
  #expect(counted?["closed"] == "1" && counted?["restarted"] == "1")
  #expect(counted?.values.allSatisfy { !$0.contains(" ") && !$0.contains("=") } == true)
}

@Test func aButtonCarriesItsTapAsItWas() {
  let taps: [WidgetTap] = [
    .lockNow, .undo, .turnOn, .imOutside, .notTonight(message: "write-tasks"),
    .answer(offer: UUID(), yes: true), .answer(offer: UUID(), yes: false), .open("tasks"),
  ]
  for tap in taps { #expect(WidgetTap(text: tap.text) == tap) }
  #expect(WidgetTap(text: "unlock") == nil)
  #expect(WidgetTap(.lock(.endEarlyLock)) == nil)
  #expect(WidgetTap(.lock(.keepLocked)) == nil)
}
