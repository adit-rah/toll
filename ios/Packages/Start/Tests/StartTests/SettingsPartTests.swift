import Foundation
import Pages
import Promises
import Proof
import SavedFiles
import SettingsPages
import StandIns
import Start
import Synchronization
import Testing

@testable import StartKeepers

/// A disk whose files can't be opened for a while, as before a phone is first unlocked.
private final class LockedPhoneDisk: Disk {
  let isShut = Mutex(true)
  private let disk = PhoneDisk()

  func look(at url: URL) -> OnDisk {
    let found = disk.look(at: url)
    return isShut.withLock { $0 } && found != .nothing ? .shut : found
  }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    try disk.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func move(_ url: URL, over other: URL) throws { try disk.move(url, over: other) }
  func copy(_ url: URL, to other: URL) throws { try disk.copy(url, to: other) }
  func changed(_ url: URL) -> Date? { disk.changed(url) }
  func remove(_ url: URL) throws { try disk.remove(url) }
  func names(in folder: URL) -> [String]? { disk.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws { try disk.keepOutOfBackup(url) }
  func make(folder: URL) throws { try disk.make(folder: folder) }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { disk.hold(url, body) }
}

/// What someone sets, says and deletes in Settings, on a real folder.
@MainActor struct SettingsPartTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private let naps = FactKey<Bool>("naps")
  private let outside = FactKey<Bool>("outside.today")
  private let city = SkyPlace(
    city: "Bergen", latitude: 60, longitude: 5, timeZone: "Europe/Oslo", snowyWinters: true,
    corrected: true)

  fileprivate func with(_ body: () async throws -> Void) async throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try await body()
  }

  fileprivate func part(_ disk: any Disk = PhoneDisk()) -> SettingsPart {
    SettingsPart(PartContext(kept: folder, disk: disk))
  }

  fileprivate func now() throws -> Snapshot {
    var now = try #require(Pages.moments.first).now
    now.facts = Facts()
    now.own = OwnState()
    return now
  }

  fileprivate func shown(_ part: SettingsPart, _ now: Snapshot) -> Snapshot {
    var now = now
    part.fill(&now)
    return now
  }

  @discardableResult
  fileprivate func send(_ command: SettingsCommand, to part: SettingsPart, _ now: Snapshot)
    async throws -> PartAnswer?
  {
    await part.carryOut(.own(try OwnCommand(SettingsCommand.part, command)), at: now.now)
  }

  private func tell(_ question: PlanQuestion, _ answers: [String], _ part: SettingsPart) async {
    // The plan has to hear it too.
    let answer = await part.carryOut(
      .plan(.told(question: question.rawValue, answers: answers)), at: .distantPast)
    #expect(answer == nil)
  }

  private func onDisk() throws -> String {
    try FileManager.default.subpathsOfDirectory(atPath: folder.path).compactMap {
      try? String(contentsOf: folder.appending(path: $0), encoding: .utf8)
    }.joined()
  }

  /// No part knows places, so iPhone is never asked about them.
  @Test func theLocationRowIsNotDrawn() async throws {
    try await with {
      var now = try now()
      now.allowed = [:]
      let seen = shown(part(), now)
      let page = Settings.page(.canUse, Settings.start(.canUse, seen), seen)
      let rows = page.parts.flatMap { part -> [Row] in
        if case .rows(let rows) = part { rows } else { [] }
      }
      #expect(rows.contains { $0.id == SystemQuestion.health.rawValue })
      #expect(!rows.contains { $0.id == SystemQuestion.location.rawValue })
    }
  }

  @Test func everythingIsThereTheNextTimeTheAppOpens() async throws {
    try await with {
      var now = try now()
      now.calendar.timeZone = try #require(TimeZone(identifier: city.timeZone))
      let first = part()
      let order = HomeOrder(
        order: [.tasks, .lastNight, .thisWeek, .test, .daytimeLock], hidden: [.lastNight])
      #expect(try await send(.home(order), to: first, now) == .done)
      #expect(try await send(.back(now.night), to: first, now) == .done)
      #expect(try await send(.set(fact: naps.id, .yes(true)), to: first, now) == .done)
      #expect(await first.carryOut(.window(.setSky(city)), at: now.now) == .done)
      await tell(.outside, ["yes"], first)

      let seen = shown(part(), now)
      #expect(seen.own[.homeOrder] == order && seen.own[.back] == now.night)
      #expect(seen.own[.told] == ["outside": ["yes"]])
      #expect(seen.facts[naps]?.value == true && seen.facts[naps]?.source == .told)
      #expect(seen.sky == city)
    }
  }

  @Test func theirCityIsTheSkyOnlyWhereThePhoneKeepsItsTime() async throws {
    try await with {
      var now = try now()
      let part = part()
      await part.carryOut(.window(.setSky(city)), at: now.now)
      now.calendar.timeZone = try #require(TimeZone(identifier: city.timeZone))
      #expect(shown(part, now).sky == city)
      now.calendar.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
      #expect(shown(part, now).sky == now.sky)
    }
  }

  @Test func whatWasSaidAboutTheirHealthIsNeverKeptHere() async throws {
    try await with {
      let part = part()
      await tell(.health, ["yes"], part)
      await tell(.healthSigns, ["sleepyByDay"], part)
      await tell(.lieAwake, ["no"], part)
      #expect(try onDisk().contains("lieAwake"))
      let saved = try onDisk()
      #expect(!saved.contains("health") && !saved.contains("sleepyByDay"))
    }
  }

  @Test func whatIsDeletedIsGoneFromThePhone() async throws {
    try await with {
      let now = try now()
      let part = part()
      try await send(.set(fact: naps.id, .yes(true)), to: part, now)
      await part.carryOut(.window(.setSky(city)), at: now.now)
      await tell(.keepsUp, ["worry"], part)
      try await send(.forget(fact: "told.keepsUp"), to: part, now)
      try await send(.forget(fact: "sky"), to: part, now)
      try await send(.forget(fact: naps.id), to: part, now)
      #expect(try !onDisk().contains("worry") && !onDisk().contains("Bergen"))

      // Whoever finds it again that day, it isn't shown until the next.
      var again = now
      again.facts[naps] = Fact(true, source: .told, asOf: now.now)
      #expect(shown(part, again).facts[naps] == nil)
      again.now = now.now.addingTimeInterval(86_400)
      #expect(shown(part, again).facts[naps] != nil)
      #expect(shown(part, now).sky == now.sky)
    }
  }

  @Test func anAnswerAboutTodayEndsWithIt() async throws {
    try await with {
      var now = try now()
      let part = part()
      try await send(.set(fact: outside.id, .yes(true)), to: part, now)
      #expect(shown(part, now).facts.value(outside, at: now.now) == true)
      now.now = now.now.addingTimeInterval(86_400)
      #expect(shown(part, now).facts[outside] == nil)
    }
  }

  @Test func aFileThatOpensLaterLosesNothing() async throws {
    try await with {
      let now = try now()
      await tell(.lieAwake, ["no"], part())
      await tell(.keepsUp, ["worry"], part())

      let disk = LockedPhoneDisk()
      let early = part(disk)
      await tell(.outside, ["yes"], early)
      try await send(.forget(fact: "told.keepsUp"), to: early, now)
      #expect(shown(early, now).own[.told] == ["outside": ["yes"]])
      #expect(try onDisk().contains("lieAwake"))

      disk.isShut.withLock { $0 = false }
      let all = ["lieAwake": ["no"], "outside": ["yes"]]
      #expect(shown(early, now).own[.told] == all)
      #expect(shown(part(), now).own[.told] == all)
      #expect(try !onDisk().contains("worry"))
    }
  }

  @Test func aBrokenFileStopsNothingAndKeepsNoDeletedAnswer() async throws {
    try await with {
      let now = try now()
      let file = folder.appending(path: "choices.json")
      try Data("{broken worry".utf8).write(to: file)
      let part = part()
      await tell(.lieAwake, ["no"], part)
      #expect(shown(self.part(), now).own[.told] == ["lieAwake": ["no"]])
      try await send(.forget(fact: "told.lieAwake"), to: part, now)
      #expect(try !onDisk().contains("worry") && !onDisk().contains("lieAwake"))
    }
  }

  @Test func whatNothingDoesYetIsNeitherShownNorTaken() async throws {
    let now = try now()
    let nobody = SettingsPart(PartContext(kept: nil))
    #expect(try await send(.understood, to: nobody, now) == .deletionRead)
    #expect(try await send(.copyNights(true), to: nobody, now) == nil)
    let seen = shown(nobody, now)
    let page = Switches.page(.notifications, Switches.start(.notifications, seen), seen)
    #expect(
      page.parts.allSatisfy {
        if case .rows = $0 { false } else { true }
      })
  }

  /// The store asks for the version where someone can read it.
  @Test func aboutShowsTheVersion() throws {
    let part = SettingsPart(PartContext(kept: nil), version: "2.0")
    let page = About.page(.about, About.start(.about, try now()), shown(part, try now()))
    let rows = page.parts.flatMap { part -> [Row] in
      if case .rows(let rows) = part { rows } else { [] }
    }
    #expect(rows.last(where: { $0.id == "version" })?.end == .nothing(Phrase("2.0")))
  }

  @Test func deletingEverythingLeavesNothingInMemory() async throws {
    let now = try now()
    let part = SettingsPart(PartContext(kept: nil))
    await tell(.lieAwake, ["no"], part)
    try await send(.set(fact: naps.id, .yes(true)), to: part, now)
    part.forget()
    #expect(shown(part, now).own[.told] == [:] && shown(part, now).facts[naps] == nil)
  }
}

@MainActor @Suite struct PickUpDueTests {
  @Test func theOldPlanIsOfferedBackOnceAndNeverAtNight() {
    var now = Snapshot.standIn()
    let last = now.night.adding(-75, in: now.calendar)
    now.past = [
      PastNight(
        last, NightRecord(night: last, planned: nil, start: .onTime, end: .onTime, version: 1))
    ]
    let part = SettingsPart(PartContext(kept: nil))
    var night = now
    night.lock = LockStatus(.due, span: nil, apps: 6, unlocksLeft: nil, version: 1)
    #expect(night.lock.isNight)
    #expect(part.due(in: night) == nil)
    #expect(part.due(in: now) == PageID("pick-up"))
    #expect(part.due(in: now) == nil)
  }
}

extension SettingsPartTests {
  @Test func theHomeScreensOrderIsThereAfterARelaunch() async throws {
    try await with {
      let order = HomeOrder(order: [.lastNight, .tasks, .test, .thisWeek], hidden: [.test])
      try await send(.home(order), to: part(), try now())
      #expect(shown(part(), try now()).own[.homeOrder]?.order == order.order + [.daytimeLock])
      #expect(shown(part(), try now()).own[.homeOrder]?.hidden == [.test])
    }
  }
}
