#if os(iOS)
  import DeviceActivity
  import Foundation
  import PhoneTest
  import PhoneTestSharedDevice
  import Promises

  /// The app's own lock and its own way of deleting, brought by whoever may load them.
  public struct RealParts: Sendable {
    let lock: @Sendable () async -> (any LockPart)?
    /// False when nothing could be deleted.
    let erase: @Sendable (Date) async -> Bool

    public init(
      lock: @escaping @Sendable () async -> (any LockPart)?,
      erase: @escaping @Sendable (Date) async -> Bool
    ) {
      self.lock = lock
      self.erase = erase
    }
  }

  /// What the pages ask of the lock. Nothing here shields an app or sets a timer: the lock does.
  enum RealTests {
    static func send(_ command: LockCommand, to parts: RealParts) async -> String {
      guard let lock = await parts.lock() else { return "The lock isn't running." }
      switch await lock.send(command, at: Date()) {
      case .done: return "Done."
      case .fromMorning: return "Kept. It starts when apps unlock."
      case .refused(.tooEarly, _): return "Too early: try in the 6 hours before your lock time."
      case .refused(.notSetUp, _): return "Set up the lock first, on “The lock on this iPhone”."
      case .refused(let why, _): return "The lock said no: \(why.rawValue)."
      }
    }

    /// What the lock holds, to be read beside the old app's screenshots. The file gets counts only.
    static func carried(_ parts: RealParts) async -> String {
      guard let lock = await parts.lock() else { return "The lock isn't running." }
      let apps = lock.status(at: Date()).apps
      let usual = lock.usual()
      let daytime = lock.daytime()
      Journal.add(
        "carried.seen",
        [
          "setUp": usual != nil && apps > 0 ? "1" : "0", "apps": "\(apps)",
          "daytime": "\(daytime.count)", "daytimeOn": "\(daytime.filter(\.on).count)",
        ])
      let days = Calendar.current.shortWeekdaySymbols
      var lines = ["\(apps) apps chosen"]
      for (day, hours) in (usual?.byWeekday ?? [:]).sorted(by: { $0.key < $1.key })
      where days.indices.contains(day - 1) {
        lines.append("\(days[day - 1]): \(clock(hours.lock)) to \(clock(hours.unlock))")
      }
      if usual == nil { lines.append("No lock times") }
      for one in daytime {
        lines.append(
          "\(one.name): \(clock(one.from)) to \(clock(one.to)), \(one.on ? "on" : "off")")
      }
      return lines.joined(separator: "\n")
    }

    private static func clock(_ time: TimeOfDay) -> String {
      String(format: "%d:%02d", time.minutes / 60, time.minutes % 60)
    }

    /// Read before anything is set up again, so what's listed outlived the delete.
    static func look() async -> String {
      let timers = DeviceActivityCenter().activities.filter { !$0.rawValue.hasPrefix("phonetest.") }
      let shut = await Reading.shut()
      Journal.add("reinstall.look", ["timers": "\(timers.count)", "shut": "\(shut.shields)"])
      return "\(timers.count) timers listed, \(shut.shields) shields shut."
    }

    static func urgent(_ parts: RealParts) async -> String {
      guard let lock = await parts.lock() else { return "The lock isn't running." }
      let before = lock.status(at: Date())
      guard before.isLocked else { return "Nothing is locked, so there's nothing to open." }
      let asked = Date()
      let after = await lock.send(.unlock(.urgent), at: asked).status
      Journal.add(
        "urgent.try",
        [
          "before": name(before.state), "opened": after.isLocked ? "0" : "1",
          "ms": "\(Int(Date().timeIntervalSince(asked) * 1000))",
        ])
      return after.isLocked ? "Still shut. That's a fail." : "Open. Check that a chosen app opens."
    }

    /// Writes down each night the lock has recorded, once.
    static func noteNights(_ parts: RealParts) async {
      guard Journal.entries().contains(where: { $0.kind == "ontime.begin" }),
        let lock = await parts.lock()
      else { return }
      let known = Set(Journal.entries().filter { $0.kind == "ontime.night" }.map(\.fields))
      for record in lock.nights() {
        guard let span = record.planned else { continue }
        let fields = [
          "night": "\(record.night.year)-\(record.night.month)-\(record.night.day)",
          "start": name(record.start), "end": name(record.end),
          "lockAt": Entry.stamp(span.lock), "unlockAt": Entry.stamp(span.unlock),
        ]
        if !known.contains(fields) { Journal.add("ontime.night", fields) }
      }
    }

    static func erase(_ parts: RealParts) async -> String {
      guard await parts.lock()?.status(at: Date()).isLocked == true else {
        return "Lock first, so there's something to open."
      }
      guard await parts.erase(Date()) else { return "It couldn't delete. Nothing was changed." }
      let lock = await parts.lock()
      let state = lock?.status(at: Date()).state
      var isForgotten = lock?.nights().isEmpty ?? true
      if case .notSetUp = state {} else if state != nil { isForgotten = false }
      Journal.add("erase.done", ["clean": isForgotten ? "1" : "0"])
      return "Deleted. Now try a chosen app."
    }

    static func words(_ parts: RealParts) async -> String {
      guard let status = await parts.lock()?.status(at: Date()) else {
        return "The lock isn't running."
      }
      return switch status.state {
      case .locked: "Apps are locked."
      case .waiting(let opens):
        "Locked. Opens at \(opens.formatted(date: .omitted, time: .shortened))."
      case .unlocked(_, let again):
        "Open until \(again.formatted(date: .omitted, time: .shortened))."
      case .notSetUp: "The lock isn't set up."
      case .broken: "The lock can't lock."
      default: "Nothing is locked."
      }
    }

    private static func name(_ state: LockState) -> String {
      if case .waiting = state { "waiting" } else { "locked" }
    }

    private static func name(_ start: NightRecord.Start) -> String {
      switch start {
      case .onTime: "onTime"
      case .early: "early"
      case .firstUse: "firstUse"
      case .late: "late"
      case .cantTell: "cantTell"
      case .notDue: "notDue"
      case .never: "never"
      }
    }

    private static func name(_ end: NightRecord.End) -> String {
      switch end {
      case .onTime: "onTime"
      case .late: "late"
      case .imUp: "imUp"
      case .cantTell: "cantTell"
      case .notDue: "notDue"
      }
    }
  }
#endif
