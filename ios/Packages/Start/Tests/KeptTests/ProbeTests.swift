import CantSleepPages
import Foundation
import Promises
import Testing

@testable import HealthPages
@testable import LockDevice
@testable import LockRules
@testable import Messages
@testable import PlanEngine
@testable import SavedFiles
@testable import SetupPages
@testable import StartKeepers

/// Everything this version writes, written by this version.
@Suite struct ProbeTests {
  /// What the app's keepers do with it, as after a start.
  @MainActor private static func keep(_ commands: [OwnCommand], in kept: URL) {
    let setup = SetupKeeper(kept: kept)
    let health = HealthKeeper(kept: kept)
    for own in commands {
      setup.carryOut(own)
      health.carryOut(own)
    }
  }
  @MainActor private static func choose(in kept: URL) {
    let choices = NightChoices(kept: kept)
    choices.keep(topic: .house)
    choices.keep(callFirst: SomeoneToCall(name: "Robin Example", number: "555-0142"))
  }

  @Test func writeEverything() async throws {
    let out = URL(filePath: try #require(ProcessInfo.processInfo.environment["PROBE_OUT"]))
    let work = out.appending(path: "work")
    try? FileManager.default.removeItem(at: out)
    let (shared, kept) = (work, work.appending(path: "kept"))
    try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)

    let phone = await Phone(kept: kept)
    let messages = try #require(SavedStore(.messages, in: kept, format: Format(new: History())))
    let messenger = Messenger(
      appName: "Dusk", plan: phone.planner, history: History(), calendar: { [lock = phone.lock] in lock.calendar },
      save: { messages.write($0) })
    var done = 0

    /// What the app's host does with what was sent, and at each opening.
    func save(_ stage: String) async throws {
      let own = phone.sent[done...].compactMap { if case .own(let own) = $0 { own } else { nil } }
      await Self.keep(own, in: kept)
      for command in phone.sent[done...] {
        await messenger.heard(command, at: phone.now)
      }
      done = phone.sent.count
      SettingsFile(shared: shared)?.keep(SettingsCopy(of: phone.lock, phone: "6F1C0B52-9C0B-4F0E-8B7B-2B1B5B3C1D10"))
      NightsFile(kept: kept)?.fill(from: phone.lock.nights(), earlier: { [] }, at: phone.now, in: phone.calendar)
      for name in [LockFiles.book, LockFiles.spare, LockFiles.beside] {
        if case .data(let data) = phone.lock.iPhone.look(at: name) {
          try data.write(to: kept.appending(path: name))
        }
      }
      try FileManager.default.copyItem(at: work, to: out.appending(path: stage))
    }

    phone.sleeps(.init(23, 40), .init(7), weekendLater: 60)
    await phone.tap("begin")
    await phone.tap("health")
    await phone.choose("keeps", "losesTrack")
    await phone.choose("keeps", "onlyFreeTime")
    await phone.tap("answered")
    await phone.tap("use-found")
    await phone.tap("choose")
    await phone.tap("start")
    #expect(phone.page == .firstWindow, "\(phone.page)")
    await phone.choose("window", "sea")
    await phone.tap("hang")
    await phone.tap("show-me")
    await phone.tap("home")
    #expect(phone.page == .tonight)
    try await save("1-setup")

    // The next day, an answer changes.
    phone.go(7, 18)
    await phone.planner.settle(at: phone.now)
    await phone.carryOut(.plan(.told(question: "coffee", answers: ["morning"])))
    try await save("2-changed")
    await phone.carryOut(.plan(.told(question: "coffee", answers: ["smallAfterLunch"])))
    await phone.carryOut(.plan(.setLine(.dimLights, TimeOfDay(21, 45), ends: nil)))
    await phone.carryOut(.plan(.remove(.goOutside)))
    await phone.carryOut(.plan(.add(.tomorrowsTasks)))
    await phone.carryOut(.plan(.told(question: "health", answers: ["no"])))
    try await save("3-more")

    // Weeks of using it, saying yes to what's offered.
    for night in 0..<45 {
      _ = await phone.live(1)
      messenger.shown(messenger.card(for: phone.snapshot)?.message.id ?? "", at: phone.now)
      if let offer = phone.planner.offer(at: phone.now) {
        await phone.carryOut(.plan(.answer(offer.id, yes: night % 3 != 2)))
      }
      if night == 20 { await phone.carryOut(.plan(.set(.ill, true))) }
      if night == 26 { await phone.carryOut(.plan(.set(.ill, false))) }
      for question in phone.planner.questions(at: phone.now) where question == .awakeLonger {
        await phone.carryOut(.plan(.told(question: question.rawValue, answers: ["no"])))
      }
    }
    await phone.carryOut(.lock(.lockNow(from: .app)))
    await Self.choose(in: kept)
    SavedStore<Bool>(.startNote, in: shared)?.write(true)
    SavedStore<EraseNote>(.eraseReady, in: shared)?.write(.ready)
    SavedStore<EraseNote>(.erasing, in: shared)?.write(EraseNote(asked: phone.now, left: Erased.allCases))
    try await save("4-weeks")

    // What it keeps beside a lock file from a newer version.
    let files = LockFiles(disk: SharedFolder(at: out.appending(path: "4-weeks")))
    guard case .book(let book, _) = files.read(wasHere: { true }) else {
      Issue.record("the lock's own file can't be read")
      return
    }
    #expect(files.write(book, spare: LockSpare(until: nil), beside: true))
  }
}
