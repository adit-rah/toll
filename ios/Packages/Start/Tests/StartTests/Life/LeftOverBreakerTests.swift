import Foundation
import Keeping
import PlanEngine
import Promises
import Testing

@testable import SavedFiles
@testable import Start
@testable import StartDevice

/// What the last opening wrote down and didn't get to do, found by the next one.
@MainActor @Suite(.serialized) struct LeftOverBreakerTests {
  /// The next opening's lock says no as well. Either it's kept for later or they're told.
  @Test func aNoToWhatWasLeftIsSaidOrTriedAgain() async {
    let someone = await Someone.ready("unlocks")
    someone.start.asked?.write(
      LockAsked([.init(.setRules(NightRules(unlocksAWeek: 5)), at: someone.now)]))
    let next = Someone(on: someone.iPhone.asItIs())
    next.now = someone.now
    next.iPhone.set { $0.isFull = true }
    await next.launch()
    let read = next.host.snapshot()
    let refused = read.facts.value(FactKey<LockAnswer.Refusal>("lock.refused"), at: read.now)
    next.iPhone.set { $0.isFull = false }
    let last = await next.reopened()
    #expect(refused != nil || last.host.snapshot().rules.unlocksAWeek == 5)
  }

  /// "Skip tonight" in the evening, and the app opened next morning: that night is over.
  @Test func lastNightsSkipDoesNotSkipTonight() async {
    let someone = await Someone.ready("tonight")
    let asked = LockAsked([.init(.skipTonight, at: someone.now)])
    someone.wait(till: 9)
    let without = await someone.reopened()
    someone.start.asked?.write(asked)
    let with = await someone.reopened()
    #expect(with.status.span == without.status.span)
    #expect(with.status.state == without.status.state)
  }

  /// The same tapped in the morning is about the evening to come.
  @Test func thisMorningsSkipStillSkipsTonight() async {
    let someone = await Someone.ready("tonight")
    someone.wait(till: 9)
    await someone.front()
    let copy = Someone(on: someone.iPhone.asItIs())
    copy.now = someone.now
    await copy.launch()
    _ = await copy.host.carryOut(.send(.lock(.skipTonight)))
    await copy.host.settled()
    someone.start.asked?.write(LockAsked([.init(.skipTonight, at: someone.now)]))
    someone.wait(till: 18)
    copy.wait(till: 18)
    let late = await someone.reopened()
    let inTime = await copy.reopened()
    #expect(late.status.span == inTime.status.span)
    #expect(late.status.state == inTime.status.state)
  }

  /// "Skip today" for a daytime lock, asked in the afternoon, says nothing about the next morning.
  @Test func yesterdaysSkippedDaytimeLockIsBackToday() async {
    let id = UUID()
    let someone = await Someone.ready("tonight", hour: 14)
    let lock = DaytimeLock(
      id: id, name: "Work", weekdays: Set(1...7), from: TimeOfDay(10, 0), to: TimeOfDay(17, 0))
    _ = await someone.host.carryOut(.send(.lock(.saveDaytime(lock))))
    await someone.host.settled()
    let asked = LockAsked([.init(.skipDaytimeToday(id), at: someone.now)])
    someone.wait(till: 9)
    let without = await someone.reopened()
    someone.start.asked?.write(asked)
    let with = await someone.reopened()
    without.wait(till: 10, 30)
    with.wait(till: 10, 30)
    #expect(with.status == without.status)
    #expect(with.iPhone.isShut == without.iPhone.isShut)
  }

  /// One command this version doesn't know costs that one, and not the others.
  @Test func anUnknownCommandLeavesTheOthers() async throws {
    let someone = await Someone.ready("tonight")
    let known = LockAsked([.init(.setRules(NightRules(unlocksAWeek: 5)), at: someone.now)])
    someone.start.asked?.write(known)
    let file = someone.iPhone.folder.appendingPathComponent("asked.json")
    var text = try String(contentsOf: file, encoding: .utf8)
    let start = try #require(text.range(of: "["))
    text.insert(contentsOf: #"{"at":0,"command":{"somethingNew":{}}},"#, at: start.upperBound)
    try text.write(to: file, atomically: true, encoding: .utf8)
    let next = await someone.reopened()
    #expect(next.host.snapshot().rules.unlocksAWeek == 5)
  }

  /// What someone wants forgotten isn't in a copy beside the file either. The plan takes the copies away
  /// right after it's written, and by then the file has to be.
  @Test(arguments: [false, true]) func whatIsForgottenIsInNoCopy(_ isBehind: Bool) async throws {
    let someone = await Someone.ready("tonight")
    let folder = someone.iPhone.folder
    let file = folder.appendingPathComponent("plan.json")
    var text = try String(contentsOf: file, encoding: .utf8)
    // One entry in it is damaged.
    let start = try #require(text.range(of: #""minutes":1385"#))
    text.replaceSubrange(start, with: #""minutes":"late""#)
    let iPhone = SimPhone()
    let plan = iPhone.folder.appendingPathComponent("plan.json")
    try text.write(to: plan, atomically: true, encoding: .utf8)
    let gates = Gates(disk: iPhone) { false }
    let behind = Behind()
    let files = BehindFiles(gates.files, behind) { gates.now.waiting.door }
    let store = try #require(
      GatedPlan(
        kept: iPhone.folder, gate: gates.now, disk: iPhone, files: isBehind ? files : nil))
    _ = store.write(PlanContents())
    store.deleteCopies()
    await behind.settled()
    let left = try FileManager.default.contentsOfDirectory(atPath: iPhone.folder.path)
    #expect(left.filter { $0.hasPrefix("plan") } == ["plan.json"])
  }
}
