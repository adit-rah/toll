import Foundation

/// Step 2's state file: one window, one home, one blocklist (schema 1). Only read, to migrate.
struct LegacyStateV1: Decodable {
  struct Settings: Decodable {
    var window: TimeWindow?
    var home: Home?
    var blocked: Data?
  }

  struct Home: Decodable {
    var latitude: Double
    var longitude: Double
    var radiusMeters: Double
  }

  struct OldPresence: Decodable {
    var isHome: Bool
    var at: Date
  }

  var settings: Settings
  var pending: Settings?
  var presence: OldPresence?
  var homeCheck: String?
  var setupFinishedAt: Date?
  var trialStart: Date?
  var purchased: Bool?
  var entitled: Bool?
  var blockOn: Bool?
  var blockEndsAt: Date?
  var lastNightEnd: Date?
  var clockAnchor: ClockAnchor?
  var door: Door?
  var unlocks: UnlockSupply?
  var doorAskedAt: Date?
}

enum Migration {
  static let homeID = PlaceID("home")
  static let sleepID = BlockID("sleep")

  /// Schema 1 becomes a Sleep block at a Home place (docs/architecture.md). Window schedules are left
  /// unset so the new ones replace step 2's. App counts are filled in by the app on its next launch;
  /// only it can open the selection.
  static func fromV1(_ old: LegacyStateV1) -> DuskState {
    var state = DuskState()
    guard let window = old.settings.window else { return state }
    let home = old.settings.home.map {
      Place(
        id: homeID, name: "Home", latitude: $0.latitude, longitude: $0.longitude,
        radiusMeters: $0.radiusMeters)
    }
    let sleep = Block(
      id: sleepID, name: Copy.Setup.nightName, kind: .sleep, place: home?.id,
      schedule: .everyDay(window), apps: old.settings.blocked)
    state.blocks = [sleep]
    state.places = home.map { [$0] } ?? []
    if let pending = old.pending, let window = pending.window {
      var edit = sleep
      edit.schedule = .everyDay(window)
      edit.apps = pending.blocked
      state.pending[sleep.id] = .save(edit)
    }
    if let presence = old.presence, let home {
      state.presence[home.id] = Presence(isInside: presence.isHome, at: presence.at)
    }
    state.location = old.homeCheck == "windowOnly" ? .scheduleOnly : .places
    state.setupFinishedAt = old.setupFinishedAt
    state.trial.start = old.trialStart
    state.trial.purchased = old.purchased ?? false
    state.trial.entitled = old.entitled ?? true
    if old.blockOn == true, let end = old.blockEndsAt { state.runtime.active[sleep.id] = end }
    state.runtime.lastEnd[sleep.id] = old.lastNightEnd
    state.runtime.clockAnchor = old.clockAnchor
    state.door = old.door
    state.supplies[sleep.id] = old.unlocks
    state.doorAskedAt = old.doorAskedAt
    state.gap = .existing
    state.after.offered = true
    return state
  }
}

extension Migration {
  /// One step from a schema to the next, on the file's JSON as it was written. A step never reads
  /// today's types, so a later change to `Block` can't break reading an old file; the fixtures in
  /// `Tests/TollCoreTests/Fixtures/state` are the frozen shapes each step starts from.
  struct Step: Sendable {
    let from: Int
    let run: @Sendable ([String: Any]) -> [String: Any]
  }

  static let steps: [Step] = [
    Step(from: 2, run: v2to3), Step(from: 3, run: v3to4), Step(from: 4, run: v4to5),
    Step(from: 5, run: v5to6), Step(from: 6, run: v6to7), Step(from: 7, run: v7to8),
    Step(from: 8, run: v8to9), Step(from: 9, run: v9to10),
    Step(from: 10, run: v10to11), Step(from: 11, run: v11to12), Step(from: 12, run: v12to13),
    Step(from: 13, run: v13to14), Step(from: 14, run: v14to15),
  ]

  /// Every step from `schema` to the current one, in order.
  static func upgrade(_ object: [String: Any], from schema: Int) -> [String: Any] {
    steps.filter { $0.from >= schema }.sorted { $0.from < $1.from }.reduce(object) { $1.run($0) }
  }

  /// 2 to 3: a file without a gap is from before D76. It keeps its night as it was and is offered
  /// the gap once. That was a decoder's default, and a default must never carry a decision.
  @Sendable static func v2to3(_ old: [String: Any]) -> [String: Any] {
    var new = old
    if new["gap"] == nil { new["gap"] = ["offered": true] }
    if new["flows"] == nil { new["flows"] = [String: Any]() }
    new["schema"] = 3
    new["minReader"] = 2
    return new
  }

  /// 3 to 4 (#144): the stored night is now the person's sleep, and the lock adds a buffer each
  /// side. Their night stays as it was: sleep is the hours they set, the buffer before is their
  /// gap, growing toward D76's 60 as it did, and there's no buffer after. The one-time flow "Fit
  /// Dusk to your sleep" offers it once (`offered`).
  @Sendable static func v3to4(_ old: [String: Any]) -> [String: Any] {
    var new = old
    var gap = new["gap"] as? [String: Any] ?? [:]
    if gap["target"] == nil { gap["target"] = TollConfig.defaults.gap.cap }
    new["gap"] = gap
    if new["after"] == nil {
      new["after"] =
        [
          "minutes": 0, "mode": Gap.Mode.fixed.rawValue,
          "target": TollConfig.defaults.after.target, "offered": true,
        ] as [String: Any]
    }
    if new["health"] == nil { new["health"] = false }
    new["schema"] = 4
    new["minReader"] = 4
    return new
  }

  /// 4 to 5 (#155): personal timing. Nobody had chosen it, so it's off, with no start held.
  @Sendable static func v4to5(_ old: [String: Any]) -> [String: Any] {
    var new = old
    if new["timing"] == nil { new["timing"] = ["on": false] }
    new["schema"] = 5
    new["minReader"] = DuskState.minReader
    return new
  }

  /// 5 to 6 (D123): Dawn. Nobody had turned it on, so it's off, with no reminder and no run. The
  /// reader stays where personal timing put it.
  @Sendable static func v5to6(_ old: [String: Any]) -> [String: Any] {
    var new = old
    if new["dawn"] == nil { new["dawn"] = ["on": false, "reminder": false] }
    new["schema"] = 6
    return new
  }

  /// 6 to 7 (D132): the heads-up waits to be chosen. Before, it was on unless switched off, so a
  /// file's `true` may be a choice or only the default, which the file can't tell apart. It's
  /// left unsettled, and the app settles it once against iOS's answer (`HeadsUp.settle`). Off
  /// stays off: that was the person's.
  @Sendable static func v6to7(_ old: [String: Any]) -> [String: Any] {
    var new = old
    if new["headsUp"] as? Bool != false { new["headsUp"] = nil }
    new["schema"] = 7
    return new
  }

  /// 7 to 8 (D130): no clock had jumped, so there's nothing to add. An older build drops a jump it
  /// can't read and loses only the guard, so the reader stays.
  @Sendable static func v7to8(_ old: [String: Any]) -> [String: Any] {
    var new = old
    new["schema"] = 8
    return new
  }

  /// 8 to 9 (D136): each block has its own pauses. The pool every block shared becomes the
  /// night's, spent count and week included, so the night has what it had left; every other block
  /// starts its week with nothing spent. Every block keeps the three a week, 60 s and 10 minutes
  /// it had. A pause under way keeps no block, so it lifts every block until it ends, as it was
  /// started to. The reader stays until a count is changed: an older build then only refills
  /// every block's pauses to the shared three.
  @Sendable static func v8to9(_ old: [String: Any]) -> [String: Any] {
    var new = old
    let defaults = TollConfig.defaults
    let pauses: [String: Any] = [
      "weekly": defaults.unlocks.max, "waitSeconds": defaults.door.waitSeconds,
      "minutes": defaults.door.minutes,
    ]
    var blocks = new["blocks"] as? [[String: Any]] ?? []
    for index in blocks.indices where blocks[index]["pauses"] == nil {
      blocks[index]["pauses"] = pauses
    }
    new["blocks"] = blocks
    let night = blocks.first { $0["kind"] as? String == Block.Kind.sleep.rawValue }
    if let pool = new["unlocks"], let id = night?["id"] as? String {
      new["supplies"] = [id: pool]
    } else {
      new["supplies"] = [String: Any]()
    }
    new["unlocks"] = nil
    new["schema"] = 9
    return new
  }

  /// 9 to 10 (D140): nothing was kept open inside a category, and breathing had only the tone,
  /// so there's nothing to add. The reader stays until a block keeps an app open.
  @Sendable static func v9to10(_ old: [String: Any]) -> [String: Any] {
    var new = old
    new["schema"] = 10
    return new
  }

  /// 10 to 11 (D141): nobody had turned Dusk off, so there's nothing to add; a missing `offs` is
  /// on. The reader stays until Dusk is turned off.
  @Sendable static func v10to11(_ old: [String: Any]) -> [String: Any] {
    var new = old
    new["schema"] = 11
    return new
  }

  /// 11 to 12 (D146): no notice that the free nights' skips had run out was sent before it, so
  /// there's nothing to add. A build before it loses only that one was sent, and could send it
  /// again, so the reader stays.
  @Sendable static func v11to12(_ old: [String: Any]) -> [String: Any] {
    var new = old
    new["schema"] = 12
    return new
  }
}

extension Migration {
  /// 12 to 13 (D151): the night's rules were saved on the evenings their nights begin on, but
  /// read as the days their sleep starts, so a bed after midnight took the next evening's hours:
  /// Thursday night got Friday's. Each night's rule with a bed from midnight to noon moves to the
  /// day after, the night's own and a held edit's; a rule for every night, a bed before midnight
  /// and every other block are left as they are.
  @Sendable static func v12to13(_ old: [String: Any]) -> [String: Any] {
    var new = old
    if let blocks = new["blocks"] as? [[String: Any]] {
      new["blocks"] = blocks.map(refiled)
    }
    if var pending = new["pending"] as? [String: Any] {
      for (id, edit) in pending {
        guard var edit = edit as? [String: Any], var save = edit["save"] as? [String: Any],
          let block = save["_0"] as? [String: Any]
        else { continue }
        save["_0"] = refiled(block)
        edit["save"] = save
        pending[id] = edit
      }
      new["pending"] = pending
    }
    new["schema"] = 13
    return new
  }

  /// A night's rules, each with a bed after midnight a day later.
  static func refiled(_ block: [String: Any]) -> [String: Any] {
    guard block["kind"] as? String == Block.Kind.sleep.rawValue,
      var schedule = block["schedule"] as? [String: Any],
      let rules = schedule["rules"] as? [[String: Any]]
    else { return block }
    schedule["rules"] = rules.map { rule in
      // Every night counts only the days the decoder reads, so a junk day can't make one look
      // like some nights.
      guard let days = rule["days"] as? [Int], Set(days.filter((1...7).contains)).count < 7,
        let window = rule["window"] as? [String: Any], let start = window["start"] as? String,
        let hour = start.split(separator: ":").first.flatMap({ Int($0) }), hour < 12
      else { return rule }
      var moved = rule
      // Monday is 1 and Sunday 7; a day that can't be read is left for the decoder to drop.
      moved["days"] = days.map { (1...7).contains($0) ? $0 % 7 + 1 : $0 }
      return moved
    }
    var block = block
    block["schedule"] = schedule
    return block
  }
}

extension Migration {
  /// 13 to 14 (D153): `runtime.alwaysSince`, the places' renewal due since Always was given. A file
  /// from before it has none due: whatever iOS kept, an older build already took.
  @Sendable static func v13to14(_ old: [String: Any]) -> [String: Any] {
    var new = old
    new["schema"] = 14
    return new
  }
}

extension Migration {
  /// 14 to 15 (D163): `trial.subscription`, Monthly as the app last heard it. A file from before
  /// it has none: Legacy Edition, `trial.purchased`, keeps its key and meaning.
  @Sendable static func v14to15(_ old: [String: Any]) -> [String: Any] {
    var new = old
    new["schema"] = 15
    return new
  }
}
