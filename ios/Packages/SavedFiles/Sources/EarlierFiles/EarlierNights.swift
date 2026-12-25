import Foundation
import Promises

/// The nights the earlier app recorded, as far back as it kept them.
public enum EarlierNights {
  /// From its log, one night to a line. A night written again later counts as it was last written, and
  /// a line that can't be read costs only itself. Sleep from Apple Health sits in some lines and is
  /// left there.
  public static func read(log: Data) -> [NightRecord] {
    var best: [Night: (written: Int, record: NightRecord)] = [:]
    for line in log.split(separator: 0x0A) {
      guard let line = Raw(json: Data(line)), let night = night(line["night"].text) else {
        continue
      }
      let written = line["rev"].int ?? 1
      if let held = best[night], held.written >= written { continue }
      best[night] = (written, record(night, line))
    }
    return best.values.map(\.record).sorted { $0.night < $1.night }
  }

  /// From the copy in the Keychain, one text to a year. Nil when it can't be read: then it says
  /// nothing, and nothing may be written over it.
  public static func read(year text: String, in calendar: Calendar) -> [NightRecord]? {
    var lines = text.split(separator: "\n").map { $0.split(separator: " ").map(String.init) }
    guard let first = lines.first, first.count == 3, first[0] == EarlierNames.nightsHeader,
      first[1] == "1", let year = Int(first[2])
    else { return nil }
    lines.removeFirst()
    let nights = lines.compactMap { record(year: year, $0, in: calendar) }
    return nights.count == lines.count ? nights : nil
  }

  /// Both, each night once. The log says more, so it wins.
  public static func merged(_ log: [NightRecord], _ copies: [NightRecord]...) -> [NightRecord] {
    var all: [Night: NightRecord] = [:]
    for night in copies.joined() {
      // The same night from two phones: the one where something locked.
      if all[night.night]?.locked != true { all[night.night] = night }
    }
    for night in log { all[night.night] = night }
    return all.values.sorted { $0.night < $1.night }
  }

  /// The usual times, from the last night there is, for someone whose own file can't be read.
  public static func usual(from log: Data, in calendar: Calendar) -> UsualHours? {
    guard let span = read(log: log).last(where: { $0.planned != nil })?.planned else { return nil }
    func time(_ date: Date) -> TimeOfDay {
      let parts = calendar.dateComponents([.hour, .minute], from: date)
      return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
    }
    return UsualHours(every: .init(lock: time(span.lock), unlock: time(span.unlock)))
  }

  private static func night(_ text: String?) -> Night? {
    let parts = (text ?? "").split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else {
      return nil
    }
    return Night(year: parts[0], month: parts[1], day: parts[2])
  }

  private static func record(_ night: Night, _ line: Raw) -> NightRecord {
    let lock = line[EarlierNames.nightsLock]
    let before = (line["gap_min"].int ?? 0) - (line["action_offset_min"].int ?? 0)
    let planned = line["planned_bedtime"].date.flatMap { bed in
      line["planned_wake"].date.flatMap { wake -> Span? in
        let from = bed - Double(max(0, before) * 60)
        let until = wake + Double(max(0, line["after_min"].int ?? 0) * 60)
        return from < until ? Span(lock: from, unlock: until) : nil
      }
    }
    let version = lock["lock_version"].int ?? 0
    let ran = lock["ran"].bool ?? (line["block_start"].date != nil)
    guard ran else {
      let why = whyNotDue(line, lock)
      let missed = lock["outcome"].text == "missed"
      return NightRecord(
        night: night, planned: planned, start: why != nil ? .notDue : missed ? .never : .cantTell,
        end: why != nil ? .notDue : .cantTell, version: version, whyNotDue: why)
    }
    return NightRecord(
      night: night, planned: planned,
      start: start(line, planned, wasOnTime: lock["outcome"].text == "on_time"),
      end: end(line["block_end"].date, planned), unlocks: max(0, line["unlocks_used"].int ?? 0),
      version: version)
  }

  private static func whyNotDue(_ line: Raw, _ lock: Raw) -> NightRecord.WhyNotDue? {
    if lock["paused"].bool == true { return .paused }
    if line["away_all_night"].bool == true { return .notAtHome }
    if lock["screen_time_off"].bool == true { return .notSetUp }
    return lock["outcome"].text == "not_due" ? .paused : nil
  }

  private static func start(_ line: Raw, _ planned: Span?, wasOnTime: Bool) -> NightRecord.Start {
    guard let began = line["block_start"].date, let planned else { return .onTime }
    let minutes = Int((began.timeIntervalSince(planned.lock) / 60).rounded())
    if minutes < 0 { return .early(minutes: -minutes) }
    if minutes <= 2 || wasOnTime { return .onTime }
    // It locked when they came home, as it was meant to.
    if let home = line["home_arrival"].date, abs(began.timeIntervalSince(home)) <= 15 * 60 {
      return .onTime
    }
    return .late(minutes: minutes)
  }

  private static func end(_ ended: Date?, _ planned: Span?) -> NightRecord.End {
    guard let ended, let planned else { return .cantTell }
    let minutes = Int((ended.timeIntervalSince(planned.unlock) / 60).rounded())
    if minutes > 2 { return .late(minutes: minutes) }
    return minutes < -2 ? .cantTell : .onTime
  }

  /// A line of the copy: the day, whether it locked, then its minutes from noon.
  private static func record(year: Int, _ fields: [String], in calendar: Calendar) -> NightRecord? {
    guard fields.count >= 9, fields[0].count == 4, let day = Int(fields[0]),
      ["0", "1"].contains(fields[1]),
      fields[2...7].allSatisfy({ $0 == "-" || Int($0) != nil })
    else { return nil }
    let night = Night(year: year, month: day / 100, day: day % 100)
    let ran = fields[1] == "1"
    let isOff = fields.count > 9 && fields[9] == "1"
    guard ran else {
      return NightRecord(
        night: night, planned: nil, start: isOff ? .notDue : .cantTell,
        end: isOff ? .notDue : .cantTell, version: 0, whyNotDue: isOff ? .paused : nil)
    }
    // It never held a plan, so this is when it locked, and it counts as a night that did.
    let noon = night.date(at: TimeOfDay(12), in: calendar)
    let times = [fields[2], fields[3]].map { Int($0) }
    let span = noon.flatMap { noon in
      times[0].flatMap { from in
        times[1].flatMap { until in
          from < until
            ? Span(lock: noon + Double(from * 60), unlock: noon + Double(until * 60)) : nil
        }
      }
    }
    return NightRecord(
      night: night, planned: span, start: .onTime, end: span == nil ? .cantTell : .onTime,
      unlocks: Int(fields[5]) ?? 0, version: 0)
  }
}
