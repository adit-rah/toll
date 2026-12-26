import Alarm
import CantSleepPages
import Foundation
import Promises
import Start
import Testing
import TheDay
import Trials

@testable import BadNightPages
@testable import QuestionPages
@testable import SavedFiles
@testable import SettingsPages
@testable import SetupPages
@testable import StartDevice
@testable import SundayPages

/// iPhone starts the app in the background while the phone is locked. No file can be opened, and
/// everyone who keeps something is made and asked all the same.
@MainActor struct LockedStartTests {
  enum Then: CaseIterable { case theAppIsStillThere, iPhoneClosedTheApp }

  /// As it's written, so that no field of any file is left out.
  private func values(_ phone: OnePhone) throws -> [String: [String: String]] {
    try phone.kept().mapValues { Fields.flat($0) }
  }

  @Test(.timeLimit(.minutes(2)), arguments: Then.allCases)
  func whatWasThereStaysAndTheRestIsAdded(_ then: Then) async throws {
    let phone = try OnePhone()
    defer { phone.remove() }
    try phone.fill()
    let before = try values(phone)

    phone.files.disk.isLocked.withLock { $0 = true }
    var host = await phone.opened()
    await host.wake()
    _ = host.snapshot()
    for command in try meanwhile() { _ = await host.carryOut(.send(command)) }
    _ = host.snapshot()

    phone.files.disk.isLocked.withLock { $0 = false }
    if then == .iPhoneClosedTheApp { host = phone.closed().host() }
    await host.refresh()
    try look(at: host.snapshot())
    // As the start does on coming back, once there's a plan.
    await phone.files.saveWhatWaits()

    // Said again now that everything is there, it's the same, and nothing is taken for undone.
    _ = await host.carryOut(.send(.own(try OwnCommand(VoiceCommand.part, VoiceCommand.play))))
    try look(at: host.snapshot())
    let after = try values(phone.closed())
    for (file, fields) in before {
      for (field, value) in fields where after[file]?[field] != value {
        let name = "\(file)\(field.replacing(".fields", with: ""))"
        #expect(
          changed.contains(where: name.hasPrefix), "\(name) is \(after[file]?[field] ?? "gone")")
      }
    }
    #expect(Set(after.keys) == Set(before.keys))
    try look(at: await phone.closed().opened().snapshot())
  }

  /// Nobody said anything, so nothing may be different.
  @Test func beingAskedChangesNothing() async throws {
    let phone = try OnePhone()
    defer { phone.remove() }
    try phone.fill()
    let before = try phone.kept()
    phone.files.disk.isLocked.withLock { $0 = true }
    let host = await phone.opened()
    await host.wake()
    phone.files.disk.isLocked.withLock { $0 = false }
    await host.refresh()
    #expect(try phone.kept() == before)
    let own = await phone.closed().opened().snapshot().own
    #expect(host.snapshot().own == own)
  }

  // MARK: What happens meanwhile

  private let day = RoughDay(
    night: Night(year: 2026, month: 12, day: 22), onHomeScreen: false, said: Made.later)

  /// One for each file. A page that couldn't read what was there starts from nothing.
  private func meanwhile() throws -> [AppCommand] {
    var setup = SetupKept()
    setup.bed = TimeOfDay(22, 15)
    setup.keepsUp = [.notSleepyYet]
    var leaving = LeavingKept()
    leaving.weekday = TimeOfDay(9, 5)
    return [
      .own(try OwnCommand(OwnState.setupPart, setup)),
      .own(try OwnCommand("leaving", leaving)),
      .own(try OwnCommand("sunday", SundayKept(keptPlan: Night(year: 2026, month: 12, day: 27)))),
      .own(try OwnCommand("keptTimes", "lights 1320 1380")),
      .own(try OwnCommand(RoughDay.part, day)),
      .own(try OwnCommand(HelpCommand.part, HelpCommand.callFirst(someone))),
      .own(try OwnCommand(VoiceCommand.part, VoiceCommand.play)),
      .evening(.nap(minutes: 20)),
      .evening(.saveTask(id: UUID(), text: "Water the plants")),
      .own(try OwnCommand(DayCommand.part, DayCommand.pick(.calendar("home")))),
      .own(try OwnCommand(TrialCommand.part, TrialCommand.notNow)),
      .own(try OwnCommand(SettingsCommand.part, SettingsCommand.back(back))),
    ]
  }
  private let back = Night(year: 2026, month: 12, day: 30)
  private let someone = SomeoneToCall(name: "Quill", number: "555-0143")

  /// The fields that somebody said something else about, by file.
  private let changed = [
    "setup.json.value.bed", "leaving.json.value.weekday", "sunday.json.value.keptPlan",
    "bad-night.json.value.day", "night.json.value.callFirst", "alarm.json.value.nap",
    "choices.json.value.back", "day.json.value.picked", "trials.json.value.refused",
  ]

  private func look(at snapshot: Snapshot) throws {
    let own = snapshot.own
    #expect(own[.back] == back && own[.told] == Made.choices.told)
    #expect(own[.homeOrder] == Made.choices.home && snapshot.sky == Made.choices.sky)
    #expect(own.day?.kept.picked == .calendar("home") && own.day?.kept.timer == Made.day.timer)
    #expect(try own.trials?.all == Made.trials().all)
    #expect(try own.trials?.refused != Made.trials().refused && own.trials?.refused != nil)
    #expect(Set(snapshot.tasks.map(\.text)) == ["Post the form", "Water the plants"])
    var setup = Made.setup
    setup.bed = TimeOfDay(22, 15)
    setup.keepsUp = [.cantStopThinking, .notSleepyYet]
    #expect(own[.setup] == setup)
    var leaving = Made.leaving
    leaving.weekday = TimeOfDay(9, 5)
    #expect(own.leaving == leaving)
    #expect(
      own[.sunday]
        == SundayKept(justTheLockAsked: true, keptPlan: Night(year: 2026, month: 12, day: 27)))
    #expect(own[OwnKey<[String]>("keptTimes")] == Made.keptTimes + ["lights 1320 1380"])
    #expect(own[.roughDay] == day)
    #expect(own.callFirst == someone && own.voiceTopic == .trains)
    #expect(own[.alarm]?.weekend == Made.alarm.weekend && own[.alarm]?.once == Made.alarm.once)
    #expect(own[.alarm]?.nap != Made.alarm.nap && own[.alarm]?.nap != nil)
    #expect(own[.health] == Made.health)
  }
}
