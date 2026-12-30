import Dispatch
import Foundation
import Promises
import Testing

@testable import Start

/// The file of what was asked of the lock answers late, and the app is open meanwhile.
@MainActor @Suite(.serialized) struct LateNoteBreakerTests {
  private static let work = DaytimeLock(
    id: UUID(), name: "Work", weekdays: Set(1...7), from: TimeOfDay(20, 30), to: TimeOfDay(21, 30))
  nonisolated private static let five = LockCommand.setRules(NightRules(unlocksAWeek: 5))

  struct End: Equatable, CustomStringConvertible {
    var state: LockState
    var span: Span?
    var isShut: Bool
    var apps: [AppChoice]
    var rules: NightRules
    var usual: UsualHours?
    var daytime: [DaytimeLock]
    var description: String {
      "\(state) \(String(describing: span)) shut \(isShut) \(apps.map(\.count)) \(daytime.count)"
    }
  }

  private func end(_ someone: Someone) async -> End {
    await someone.host.settled()
    try? await Task.sleep(for: .milliseconds(100))
    await someone.host.settled()
    let now = someone.host.snapshot()
    return End(
      state: now.lock.state, span: now.lock.span, isShut: someone.iPhone.isShut,
      apps: someone.iPhone.shutApps, rules: now.rules, usual: now.usual, daytime: now.daytime)
  }

  /// The app closed with `older` not done, and open again.
  private func reopened(
    _ before: Someone, _ older: LockCommand, isStuck: Bool
  ) async -> Someone {
    let someone = Someone(on: before.iPhone.asItIs())
    someone.now = before.now + 60
    before.start.asked?.write(LockAsked([.init(older, at: before.now)], openedBy: "2"))
    let file = "asked.json"
    try? FileManager.default.removeItem(at: someone.iPhone.folder.appendingPathComponent(file))
    try? FileManager.default.copyItem(
      at: before.iPhone.folder.appendingPathComponent(file),
      to: someone.iPhone.folder.appendingPathComponent(file))
    if isStuck { someone.iPhone.set { $0.stuckFile = file } }
    await someone.launch()
    #expect(someone.host.isKnown)
    return someone
  }

  private func pairs(_ now: Date) -> [(LockCommand, LockCommand)] {
    let calendar = SimPhone().calendar
    let at = { (hour: Int, minute: Int) in
      calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) ?? now
    }
    let morning = at(6, 0) + 86400
    let (one, two) = (AppChoice(data: Data([7]), count: 7), AppChoice(data: Data([8]), count: 8))
    return [
      (.skipTonight, .lockNow(from: .app)),
      (.tonight(Span(lock: at(21, 30), unlock: morning)), .lockLater(at(22, 45))),
      (.skipTonight, .useUsualTonight),
      (.pause(.away, until: nil), .resume),
      (.refresh(one), .choose(two)),
      (.choose(one), .refresh(two)),
      (.saveDaytime(Self.work), .deleteDaytime(Self.work.id)),
      (Self.five, .setRules(NightRules(unlocksAWeek: 2))),
    ]
  }

  /// As if the file had answered at once: the older first, and what's newer has the last word.
  @Test func theOlderIsNeverDoneOverTheNewer() async {
    let before = await Someone.ready("tonight")
    for (older, newer) in pairs(before.now) {
      let quick = await reopened(before, older, isStuck: false)
      await quick.host.settled()
      _ = await quick.host.carryOut(.send(.lock(newer)))
      let should = await end(quick)
      for _ in 1...2 {
        let late = await reopened(before, older, isStuck: true)
        let host: AppHost = late.host
        let tap = Task { _ = await host.carryOut(.send(.lock(newer))) }
        try? await Task.sleep(for: .milliseconds(300))
        late.iPhone.set { $0.stuckFile = nil }
        await tap.value
        let was = await end(late)
        // Not done, and said so, is fine too.
        let isSaid = late.host.snapshot().refusalSaid != nil
        #expect(was == should || isSaid, "\(older), then \(newer)")
      }
    }
  }

  /// It doesn't answer at all. What the page takes for done is done, or it says that it may not last.
  @Test(arguments: [LockCommand.skipTonight, five])
  func whatWasAnsweredIsDoneThoughTheFileNeverAnswers(_ command: LockCommand) async {
    let before = await Someone.ready("tonight")
    let someone = await reopened(before, .setRules(NightRules(unlocksAWeek: 4)), isStuck: true)
    _ = await someone.host.carryOut(.send(.lock(command)))
    let said = someone.host.snapshot()
    try? await Task.sleep(for: .seconds(6))
    let page = someone.host.snapshot()
    let isToldOf = page.facts.value(.lockUnsaved, at: page.now) == true || page.refusalSaid != nil
    let (lock, now) = (someone.start.lockPart, someone.now)
    let isDone =
      lock.rules() == said.rules && lock.status(at: now).span == said.lock.span
    #expect(isDone || isToldOf, "the page says so, and the lock never heard of it")
    someone.iPhone.set { $0.stuckFile = nil }
    await someone.host.settled()
  }

  /// The settings for a new iPhone, which no page needs.
  @Test func thePageComesThoughTheBackupNeverAnswers() async {
    let before = await Someone.ready("tonight")
    let someone = Someone(on: before.iPhone.asItIs())
    someone.now = before.now
    let iPhone = someone.iPhone
    iPhone.set { $0.stuckFile = "settings.json" }
    // It answers in the end, whatever is waiting for it.
    DispatchQueue.global().asyncAfter(deadline: .now() + 15) { iPhone.set { $0.stuckFile = nil } }
    let began = ContinuousClock.now
    let opening = Task { await someone.launch() }
    try? await Task.sleep(for: .milliseconds(100))
    while !someone.host.isKnown, ContinuousClock.now - began < .seconds(20) {
      try? await Task.sleep(for: .milliseconds(20))
    }
    #expect(ContinuousClock.now - began < .seconds(12), "it waited for the backup")
    await opening.value
    #expect(someone.host.isKnown)
  }
}
