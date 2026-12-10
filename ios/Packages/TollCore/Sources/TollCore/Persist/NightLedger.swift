import Foundation

/// Dusk's own record of each night (D143), kept in the Keychain and iCloud Keychain beside the free
/// nights' start, so deleting the app or moving to a new phone keeps Your sleep and the sky. It
/// holds only what Dusk itself saw: whether the lock ran, when, for how long, the reaches and the
/// pauses. Nothing from Apple Health goes in it; that's read back from Health after a restore.
///
/// One item a year, as text: a header, `dusk-nights 1 <year>`, then a line a night, oldest first:
/// `MMDD ran start end locked pauses reaches last taps off`. Times are whole minutes from the
/// night's noon, `ran` is 1 or 0, `taps` the latest reach times joined by commas, `.` for none, and
/// `-` is unknown (a record from before Dusk kept it). `off` (D141), 1 or 0, came after the first
/// build: Dusk was off that night, turned off or after the free nights; a line without it wasn't.
/// Then (D147) what the sleep model reads, so personal timing's learning comes back with Health's
/// sleep: `bed wake offset away home`, the planned bed and wake in minutes from the night's noon,
/// personal timing's offset that night, whether the person was away all night (1 or 0), and how
/// many minutes before bed they got home, at most `ledger.homeBeforeBedCap`, so the record keeps
/// only whether it was close to bed. A night without any of them is written without them. New
/// fields only ever go at a line's end, and a reader keeps the ones it doesn't know as they were;
/// anything else takes a new format number, which an older reader leaves alone. An item it can't
/// read is never written over (#140).
public enum NightLedger {
  public static let format = 1
  static let header = "dusk-nights"
  /// Minutes from noon a time is clamped to: a lock can start before its night's noon (sleep in
  /// the day, D140) and end the next afternoon at the latest.
  static let minutes = -1440...2880

  public struct Night: Equatable, Sendable {
    /// The night's day, `yyyy-MM-dd` in the Gregorian calendar (`NightLedger.key`).
    public var key: String
    public var ran: Bool
    /// Minutes from the night's noon.
    public var start: Int?
    public var end: Int?
    public var locked: Int?
    public var pauses: Int?
    public var reaches: Int?
    public var lastReach: Int?
    public var taps: [Int]?
    /// Dusk was off (D141): turned off from Settings, or after the free nights. Not a night that
    /// didn't lock, once brought back.
    public var off = false
    /// What the sleep model reads (D147); nil in a line from before, whose night comes back
    /// without it, so the model leaves it out. Planned bed and wake, in minutes from the noon.
    public var bed: Int?
    public var wake: Int?
    /// Personal timing's start that night, minutes from the plan (`action_offset_min`).
    public var offset: Int?
    public var away: Bool?
    /// Minutes before bed the person got home, 0 for at or after bed, capped; nil when no arrival
    /// was recorded.
    public var home: Int?
    /// Fields a newer build wrote after these, kept as they were.
    public var extra: [String] = []

    public init(
      key: String, ran: Bool, start: Int? = nil, end: Int? = nil, locked: Int? = nil,
      pauses: Int? = nil, reaches: Int? = nil, lastReach: Int? = nil, taps: [Int]? = nil,
      off: Bool = false, bed: Int? = nil, wake: Int? = nil, offset: Int? = nil,
      away: Bool? = nil, home: Int? = nil
    ) {
      self.key = key
      self.ran = ran
      self.start = start
      self.end = end
      self.locked = locked
      self.pauses = pauses
      self.reaches = reaches
      self.lastReach = lastReach
      self.taps = taps
      self.off = off
      self.bed = bed
      self.wake = wake
      self.offset = offset
      self.away = away
      self.home = home
    }

    /// Whether the line carries the model's fields (D147).
    var modelled: Bool {
      [bed, wake, offset, home].contains { $0 != nil } || away != nil
    }

    var year: Int? { Int(key.prefix(4)) }

    var known: Int {
      [start, end, locked, pauses, reaches, lastReach, bed, wake, offset, home]
        .compactMap(\.self).count + (taps == nil ? 0 : 1) + (away == nil ? 0 : 1)
    }

    /// Two copies of one night, from two phones on one Apple ID: the one where the lock ran, then
    /// the longer lock, then the one that knows more. A tie keeps the one already held.
    func wins(over held: Night) -> Bool {
      if ran != held.ran { return ran }
      if (locked ?? -1) != (held.locked ?? -1) { return (locked ?? -1) > (held.locked ?? -1) }
      return known > held.known
    }
  }

  /// One item as the Keychain gave it.
  public enum Reading: Equatable, Sendable {
    case none
    /// The Keychain didn't say (locked, busy): nothing is written over it this pass.
    case unknown
    /// There, but not text.
    case unreadable
    case text(String)
  }

  /// Every night held in these items, each night once. An item that can't be read adds nothing.
  public static func nights(in readings: [Reading], year: Int) -> [Night] {
    readings.reduce([]) { held, reading in
      guard case .text(let text) = reading, let nights = decode(text, year: year) else {
        return held
      }
      return merge(held, nights)
    }
  }

  /// The item's new text, with every night it held and these: nil when nothing changes, or when
  /// the item can't be read or the Keychain didn't answer, so no night is ever removed. A missing
  /// item is made only when `create` says so (`mayShare`).
  public static func update(
    _ reading: Reading, year: Int, with nights: [Night], create: Bool = true
  ) -> String? {
    let own = nights.filter { $0.year == year }
    switch reading {
    case .unknown, .unreadable: return nil
    case .none: return own.isEmpty || !create ? nil : encode(own, year: year)
    case .text(let text):
      guard let held = decode(text, year: year) else { return nil }
      let merged = merge(held, own)
      return merged == held ? nil : encode(merged, year: year)
    }
  }

  /// Both sets, each night once, in night order; a night in both keeps `held`'s unless the other
  /// wins (`Night.wins`).
  public static func merge(_ held: [Night], _ incoming: [Night]) -> [Night] {
    var byKey = Dictionary(held.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    for night in incoming {
      if let kept = byKey[night.key], !night.wins(over: kept) { continue }
      byKey[night.key] = night
    }
    return byKey.values.sorted { $0.key < $1.key }
  }

  public static func encode(_ nights: [Night], year: Int) -> String {
    let lines = nights.sorted { $0.key < $1.key }.map { night in
      let day = night.key.dropFirst(5).replacingOccurrences(of: "-", with: "")
      let taps = night.taps.map { $0.isEmpty ? "." : $0.map(String.init).joined(separator: ",") }
      let fields =
        [
          day, night.ran ? "1" : "0", text(night.start), text(night.end), text(night.locked),
          text(night.pauses), text(night.reaches), text(night.lastReach), taps ?? "-",
          night.off ? "1" : "0",
        ]
        + (night.modelled || !night.extra.isEmpty
          ? [
            text(night.bed), text(night.wake), text(night.offset),
            night.away.map { $0 ? "1" : "0" } ?? "-", text(night.home),
          ] : [])
        + night.extra
      return fields.joined(separator: " ")
    }
    return (["\(header) \(format) \(year)"] + lines).joined(separator: "\n") + "\n"
  }

  /// Nil when any of it can't be read: a newer format, another year, a line out of shape.
  public static func decode(_ text: String, year: Int) -> [Night]? {
    var lines = text.split(separator: "\n").map { $0.split(separator: " ").map(String.init) }
    guard !lines.isEmpty, lines.removeFirst() == [header, String(format), String(year)] else {
      return nil
    }
    var nights: [Night] = []
    for fields in lines {
      guard fields.count >= 9, fields[0].count == 4, Int(fields[0]) != nil,
        fields[1] == "1" || fields[1] == "0"
      else { return nil }
      let day = fields[0]
      var night = Night(key: "\(year)-\(day.prefix(2))-\(day.suffix(2))", ran: fields[1] == "1")
      var numbers: [Int?] = []
      for field in fields[2...7] {
        if field == "-" {
          numbers.append(nil)
        } else if let value = Int(field) {
          numbers.append(value)
        } else {
          return nil
        }
      }
      (night.start, night.end, night.locked) = (numbers[0], numbers[1], numbers[2])
      (night.pauses, night.reaches, night.lastReach) = (numbers[3], numbers[4], numbers[5])
      switch fields[8] {
      case "-": night.taps = nil
      case ".": night.taps = []
      default:
        let taps = fields[8].split(separator: ",").compactMap { Int($0) }
        guard taps.count == fields[8].split(separator: ",").count else { return nil }
        night.taps = taps
      }
      // Added after the first build, at the line's end (D141): missing in an older line is on.
      if fields.count > 9 {
        guard fields[9] == "1" || fields[9] == "0" else { return nil }
        night.off = fields[9] == "1"
      }
      // The model's fields (D147), all five or none.
      if fields.count > 10 {
        guard fields.count >= 15 else { return nil }
        var model: [Int?] = []
        for field in [fields[10], fields[11], fields[12], fields[14]] {
          if field == "-" {
            model.append(nil)
          } else if let value = Int(field) {
            model.append(value)
          } else {
            return nil
          }
        }
        guard ["1", "0", "-"].contains(fields[13]) else { return nil }
        (night.bed, night.wake, night.offset, night.home) = (model[0], model[1], model[2], model[3])
        night.away = fields[13] == "-" ? nil : fields[13] == "1"
      }
      night.extra = Array(fields.dropFirst(15))
      nights.append(night)
    }
    return nights
  }

  private static func text(_ value: Int?) -> String { value.map(String.init) ?? "-" }
}
