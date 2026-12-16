import Foundation
import Testing

@testable import TollCore

/// Every format the state file has had, as the build of its day wrote it (`Fixtures/state`), reads
/// as the person it held at today's schema and writes back unchanged (#140). The v2 files were made
/// by each past build's own encoder from the same set-up person: Sleep at Home, Study at the
/// library, the night on, an edit held, a pause asked.
struct StateFixtureTests {
  static let past = [
    "v1", "v2-01-blocks", "v2-02-door-app", "v2-03-screen-time", "v2-04-only-at-place",
    "v2-05-pause", "v2-06-cards", "v2-07-heads-up", "v2-08-gap", "v2-09-helpers",
    "v2-10-last-night", "v3", "v4", "v5", "v6", "v7", "v8", "v9", "v10", "v11", "v12", "v13",
    "v14",
  ]
  /// The current format; a new schema adds its own and moves this one into `past`.
  static let newest = "v15"
  /// A past shape under a newer label: a build from before #140 writes back the `schema` it read,
  /// so after a downgrade its own shape says 3. It has no `minReader`.
  static let relabelled = [
    "relabelled-v2-07": "v2-07-heads-up", "relabelled-v2-10": "v2-10-last-night",
  ]

  /// Whether fixture `name` was made at or after `other`, by number: "v10" after "v9", "v2-08-gap"
  /// after "v2-07-heads-up". Names compared as strings put "v10" before "v2".
  static func since(_ name: String, _ other: String) -> Bool {
    func rank(_ name: String) -> [Int] {
      name.dropFirst().split(separator: "-").map { Int($0) ?? 0 }
    }
    return !rank(name).lexicographicallyPrecedes(rank(other))
  }

  static func fixture(_ name: String) throws -> Data {
    let url = try #require(
      Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures/state"))
    return try Data(contentsOf: url)
  }

  @Test func everyFixtureIsListed() throws {
    let folder = try #require(Bundle.module.resourceURL).appending(path: "Fixtures/state")
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }
    #expect(Set(names) == Set(Self.past + [Self.newest] + Self.relabelled.keys))
  }

  @Test(arguments: past + [newest])
  func readsAsThePersonItHeldAndRoundTrips(_ name: String) throws {
    let data = try Self.fixture(name)
    let reading = DuskStore.reading(data)
    #expect(reading.lost == 0)
    #expect(reading.writable)
    let state = reading.state
    #expect(state.schema == DuskState.schema)
    let sleep = try #require(state.sleepBlock)
    #expect(sleep.schedule == .everyDay(usual))
    #expect(sleep.apps == Data([1]))
    #expect(sleep.place == PlaceID("home"))
    #expect(state.presence[PlaceID("home")]?.isInside == true)
    #expect(state.setupFinishedAt != nil)
    #expect(state.trial.start == date(2026, 11, 17, 15))
    #expect(state.runtime.active[BlockID("sleep")] != nil)
    #expect(state.door != nil)
    if name != "v1" {
      #expect(state.blocks.map(\.kind) == [.sleep, .study])
      #expect(state.places.count == 2)
      #expect(state.pending.count == 2)
      #expect(state.location == .places)
    }
    if !Self.since(name, "v2-08") {
      // From before D76: the night as it was, and the gap offered once.
      #expect(state.gap.minutes == 0)
      #expect(state.gap.offered)
    } else {
      #expect(state.gap.minutes == 15)
      #expect(state.gap.mode == .grows)
      #expect(!state.gap.offered)
    }
    if Self.since(name, "v4") {
      // Fitted to sleep (#144): the buffer after, both targets, and Health.
      #expect(state.gap.target == 75)
      #expect(state.after == Self.full().after)
      #expect(state.health)
    } else {
      // From before #144: the night as it was, no buffer after, and the fit offered once.
      #expect(state.gap.target == 60)
      #expect(state.after.minutes == 0)
      #expect(state.after.mode == .fixed)
      #expect(state.after.offered)
      #expect(!state.health)
      #expect(state.lockSleep?.schedule.windows.first?.end == time(7))
    }
    if Self.since(name, "v2-09") { #expect(state.helpers.breathMinutes == 5) }
    if Self.since(name, "v2-10") { #expect(state.lastNightSeen == date(2026, 11, 16, 0)) }
    if Self.since(name, "v5") {
      // Personal timing (#155): chosen, the week's start in force, the generator kept.
      #expect(state.timing == Self.full().timing)
    } else {
      #expect(state.timing == Timing())
    }
    if Self.since(name, "v10") {
      // Apps kept open inside a category, and breathing without sound (D140), with a reader that
      // keeps a build before it from locking the kept-open app with its category.
      #expect(state.blocks.map(\.keptOpen) == Self.full().blocks.map(\.keptOpen))
      #expect(state.blocks.map(\.keptOpenCount) == [0, 1])
      #expect(state.helpers.silent)
      // 14 while the places' renewal is due (D153), 15 while Monthly is kept (D163).
      #expect(state.minReader == (Self.since(name, "v15") ? 15 : Self.since(name, "v14") ? 14 : 10))
    } else {
      #expect(state.blocks.allSatisfy { $0.keptOpen == nil && $0.keptOpenCount == 0 })
      #expect(!state.helpers.silent)
    }
    if Self.since(name, "v9") {
      // Each block's own pauses (D136): their settings, their supplies, the pause's block, and
      // a reader that keeps a build before it from giving the night three again.
      #expect(state.blocks.map(\.pauses) == Self.full().blocks.map(\.pauses))
      #expect(state.supplies == Self.full().supplies)
      #expect(state.door?.block == BlockID("sleep"))
      #expect(state.doorAskedFor == BlockID("sleep"))
      #expect(
        state.minReader
          == (Self.since(name, "v15")
            ? 15 : Self.since(name, "v14") ? 14 : Self.since(name, "v10") ? 10 : 9))
    } else {
      // From before D136: every block the three a week, 60 s and 10 min it had, the shared pool
      // the night's, and a pause under way still lifting every block until it ends.
      #expect(state.blocks.allSatisfy { $0.pauses == Block.Pauses() })
      #expect(state.supplies.keys.sorted() == [BlockID("sleep")])
      #expect(state.nightSupply.spent == (name == "v1" ? 1 : 0))
      #expect(state.door?.block == nil)
      #expect(state.doorAskedFor == nil)
    }
    if Self.since(name, "v9") {
      #expect(state.dawn == Self.full().dawn)
    } else if Self.since(name, "v6") {
      // Dawn (D123): on, its reminder on, and a night it stopped.
      #expect(state.dawn == Self.full().dawn)
      #expect(state.minReader == 6)
    } else {
      #expect(state.dawn == Dawn())
      #expect(state.minReader == (name == "v5" ? 5 : DuskState.minReader))
    }
    if Self.since(name, "v7") {
      // Chosen, and the night whose heads-up came (D132).
      #expect(state.headsUp == true)
      #expect(state.runtime.headsUpNight == date(2026, 11, 16, 0))
      #expect(state.runtime.nextHeadsUp == Self.full().runtime.nextHeadsUp)
    } else if name == "v1" {
      // From before any heads-up: never chosen.
      #expect(state.headsUp == false)
    } else {
      // On by default then: settled against iOS's answer when the app next reads it.
      #expect(state.headsUp == nil)
      #expect(state.runtime.nextHeadsUp == nil)
    }
    if Self.since(name, "v11") {
      // Dusk turned off from Settings and back on (D141), the night the free nights skipped, and
      // when they ended, which lets the reader go back to the kept apps'.
      #expect(state.offs == Self.full().offs)
      #expect(state.trial.skipped == Self.full().trial.skipped)
      #expect(state.trial.ended == Self.full().trial.ended)
      // When the notice that nights off now use free nights was due (D146).
      #expect(state.trial.warned == (Self.since(name, "v12") ? Self.full().trial.warned : nil))
    } else {
      #expect(state.offs.isEmpty)
    }
    // Monthly as the app last heard it (D163); Legacy Edition keeps `purchased`.
    #expect(
      state.trial.subscription == (Self.since(name, "v15") ? Self.full().trial.subscription : nil))
    // The places' renewal due since Always was given (D153).
    #expect(
      state.runtime.alwaysSince
        == (Self.since(name, "v14") ? Self.full().runtime.alwaysSince : nil))
    // The clock's time from before it was set forward (D130).
    #expect(
      state.runtime.clockJump == (Self.since(name, "v8") ? Self.full().runtime.clockJump : nil))
    let again = try DuskStore.encoder.encode(state)
    #expect(DuskStore.decode(again) == state)
  }

  /// Read as the shape it is, so every step it needs still runs: the heads-up build's file has no
  /// gap, and is offered it once, as its own v2 label would be.
  @Test(arguments: relabelled.keys.sorted())
  func aPastShapeUnderANewerLabelStillMigrates(_ name: String) throws {
    let reading = DuskStore.reading(try Self.fixture(name))
    let original = DuskStore.reading(
      try Self.fixture(try #require(Self.relabelled[name])))
    #expect(reading.schema == 2)
    #expect(reading.writable)
    #expect(reading.state == original.state)
    #expect(reading.state.gap.offered == (name == "relabelled-v2-07"))
  }

  /// A new field can't land without a fixture: what today's encoder writes must have the newest
  /// fixture's shape. If this fails, raise `DuskState.schema`, add a migration step and its test,
  /// and add the new format as the newest fixture.
  @Test func theNewestFixtureHasTodaysShape() throws {
    let newest = try JSONSerialization.jsonObject(with: try Self.fixture(Self.newest))
    let today = try JSONSerialization.jsonObject(with: try DuskStore.encoder.encode(Self.full()))
    #expect(Self.paths(today) == Self.paths(newest))
    #expect((newest as? [String: Any])?["schema"] as? Int == DuskState.schema)
  }

  /// Every key path a value writes, ids and list positions left out.
  static func paths(_ value: Any, _ prefix: String = "") -> Set<String> {
    if let object = value as? [String: Any] {
      return object.reduce(into: Set<String>()) { result, entry in
        let path = prefix + "." + entry.key
        result.insert(path)
        result.formUnion(paths(entry.value, path))
      }
    }
    if let list = value as? [Any] {
      return list.reduce(into: Set<String>()) { $0.formUnion(paths($1, prefix + "[]")) }
    }
    return []
  }

  /// A state with every field set, as `v15.json` holds it.
  static func full() -> DuskState {
    var state = setUp()
    state.places.append(libraryPlace)
    state.blocks.append(studyBlock())
    state.setupFinishedAt = date(2026, 11, 17, 15)
    state.trial.start = date(2026, 11, 17, 15)
    state.screenTimeAllowed = true
    run(&state, date(2026, 11, 17, 23))
    var edit = sleepBlock(TimeWindow(start: time(23), end: time(7)))
    edit.name = "Night"
    state.pending[edit.id] = .save(edit)
    state.pending[BlockID("study")] = .delete
    var moved = libraryPlace
    moved.radiusMeters = 200
    state.pendingPlaces[moved.id] = moved
    var door = Door(
      block: BlockID("sleep"), rule: Block.Pauses(), at: date(2026, 11, 17, 23))
    door.openedAt = date(2026, 11, 17, 23, 1)
    door.expiresAt = date(2026, 11, 17, 23, 11)
    state.door = door
    state.doorAskedAt = date(2026, 11, 17, 23)
    state.doorAskedFor = BlockID("sleep")
    state.blocks[0].pauses.weekly = 4
    state.blocks[1].pauses = Block.Pauses(weekly: 2, waitSeconds: 120, minutes: 15)
    state.blocks[1].categoryCount = 1
    state.blocks[1].keptOpen = Data([5])
    state.blocks[1].keptOpenCount = 1
    state.helpers.silent = true
    var night = UnlockSupply()
    night.spent = 1
    night.used = 3
    night.week = date(2026, 11, 16, 0)
    var study = UnlockSupply()
    study.week = date(2026, 11, 16, 0)
    state.supplies = [BlockID("sleep"): night, BlockID("study"): study]
    state.runtime.scheduledDoor = date(2026, 11, 17, 23, 1)
    state.dismissedCards = ["home"]
    state.gap = .growing(from: 15, to: 60)
    state.gap.history = [.init(night: date(2026, 11, 17, 0), minutes: 15)]
    state.gap.pending = .grows(30)
    state.gap.change = Gap.Change(week: date(2026, 11, 16, 0), from: 15, to: 30)
    state.gap.frozenThrough = date(2026, 11, 16, 0)
    state.gap.tally = Gap.Tally(week: date(2026, 11, 16, 0))
    state.gap.tally.nights = [date(2026, 11, 16, 0)]
    state.gap.target = 75
    state.after = .growing(from: 10, to: 30)
    state.after.history = [.init(night: date(2026, 11, 17, 0), minutes: 10)]
    state.after.pending = .fixed(20)
    state.after.change = Gap.Change(week: date(2026, 11, 16, 0), from: 10, to: 20)
    state.after.tally = Gap.Tally(week: date(2026, 11, 16, 0))
    state.after.tally.nights = [date(2026, 11, 16, 0)]
    state.health = true
    state.helpers.breathMinutes = 5
    state.lastNightSeen = date(2026, 11, 16, 0)
    state.recoveredAt = date(2026, 11, 17, 9)
    state.flows["example"] = FlowRecord(
      version: 1, outcome: .notNow, at: date(2026, 11, 17, 10), notNow: 1)
    state.timing.on = true
    state.timing.history = [
      Timing.Entry(
        night: date(2026, 11, 16, 0),
        hold: Timing.Hold(start: "2026-11-16", offset: -30, prob: 0.4, settled: false)),
      Timing.Entry(night: date(2026, 11, 23, 0), hold: nil),
    ]
    state.timing.generator = "18446744073709551557"
    state.dawn = Dawn(
      on: true, reminder: true,
      run: DawnRun(
        night: date(2026, 11, 16, 0), started: date(2026, 11, 16, 23), stop: .closed,
        stoppedAt: date(2026, 11, 17, 2, 14)))
    state.runtime.headsUpNight = date(2026, 11, 16, 0)
    state.runtime.clockJump = ClockJump(
      from: ClockAnchor(bootID: "boot", offset: 0), to: date(2026, 11, 18, 8))
    state.trial.skipped = ["2026-11-16"]
    state.trial.ended = date(2026, 11, 24, 7)
    state.trial.warned = date(2026, 11, 23, 12)
    state.runtime.alwaysSince = date(2026, 11, 17, 22)
    state.trial.subscription = Subscription(
      status: .expired, until: date(2026, 12, 15, 9), renews: false,
      ended: date(2026, 12, 15, 9), seen: date(2026, 12, 15, 10), seenBoot: "boot",
      signed: date(2026, 12, 15, 8))
    state.offs = [
      DuskOff(
        since: date(2026, 11, 14, 15), until: date(2026, 11, 15, 7, 15),
        ended: date(2026, 11, 14, 21, 45))
    ]
    state.writtenBy = "0.9.0 (42)"
    return state
  }
}
