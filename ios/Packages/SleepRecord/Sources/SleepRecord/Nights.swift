import Foundation
import Promises

/// Health's stretches, read as nights.
///
/// A night that isn't here is unknown, never a night without sleep. Everything is worked out again
/// from the whole list each time, so a stretch added or deleted days later is simply there or gone.
public enum Nights {
  /// At most one a night, oldest first, and only nights whose two ends are sure. `phone` says
  /// where the iPhone was, for stretches that don't say where they were.
  public static func read(
    _ samples: [SleepSample], steps: [StepSample] = [], phone: ZoneLog, now: Date
  ) -> [SleepDay] {
    let usable = samples.filter {
      $0.kind != .awake && $0.end > $0.start && $0.end <= now
        && $0.end.timeIntervalSince($0.start) <= Numbers.longestStretch
    }
    var calendars: [String: Calendar] = [:]
    func calendar(_ name: String) -> Calendar {
      if let made = calendars[name] { return made }
      var made = Calendar(identifier: .gregorian)
      made.timeZone = TimeZone(identifier: name) ?? .gmt
      calendars[name] = made
      return made
    }
    // A sleep nobody can place on a clock isn't read at all.
    let placed = usable.filter { $0.kind == .asleep }.compactMap { sample -> SleepSample? in
      var sample = sample
      if sample.zone.flatMap(TimeZone.init(identifier:)) == nil {
        sample.zone = phone.zone(at: sample.start)
      }
      return sample.zone == nil ? nil : sample
    }
    let byWriter = Dictionary(grouping: placed) { Writer(source: $0.source, typed: $0.typed) }
    let all = byWriter.values.flatMap { joined($0, calendar: calendar) }
    var nights: [Night: Sleep] = [:]
    for sleep in once(all.filter { isNight($0, in: calendar($0.zone)) }) {
      let night = Night(containing: sleep.start, in: calendar(sleep.zone))
      if let held = nights[night], held.length >= sleep.length { continue }
      nights[night] = sleep
    }
    let measured = Sureness.sure(
      nights.values.sorted { $0.start < $1.start }, others: all,
      beds: usable.filter { $0.kind == .inBed }, calendar: calendar
    ).map { SleepDay(asleep: $0.start, wake: $0.end, zone: $0.zone) }
    guard !steps.isEmpty else { return measured }
    // Steps only fill a night Health says nothing about, not even something too unsure to use.
    let taken = Set(nights.keys)
    let filled = Steps.read(steps, phone: phone, now: now).filter { day in
      !taken.contains(Night(containing: day.asleep, in: calendar(day.zone)))
        && !usable.contains {
          $0.kind != .inBed && $0.start < day.wake && day.asleep < $0.end
        }
    }
    return (measured + filled).sorted { $0.asleep < $1.asleep }
  }

  /// Whoever is given these forgets the ones before. So with steps that took too long to read, they
  /// stand only when the sleep among them is enough by itself.
  package static func canStand(_ nights: [SleepDay], withSteps: Bool) -> Bool {
    withSteps || nights.count >= Numbers.enoughSleep
  }

  private struct Writer: Hashable {
    let source: String
    let typed: Bool
  }

  /// One writer's stretches, joined into the sleeps they are.
  private static func joined(_ samples: [SleepSample], calendar: (String) -> Calendar) -> [Sleep] {
    var close: [Sleep] = []
    for sample in samples.sorted(by: { ($0.start, $0.end) < ($1.start, $1.end) }) {
      let next = Sleep(
        start: sample.start, end: sample.end, zone: sample.zone ?? "", source: sample.source,
        typed: sample.typed, watch: sample.device == .watch)
      if let last = close.last, next.start.timeIntervalSince(last.end) <= Numbers.joinAlways {
        close[close.count - 1].take(next)
      } else {
        close.append(next)
      }
    }
    var whole: [Sleep] = []
    for next in close {
      if let last = whole.last, next.start.timeIntervalSince(last.end) <= Numbers.joinBroken,
        last.length >= Numbers.half, belongs(next, to: last, calendar: calendar(last.zone))
      {
        whole[whole.count - 1].take(next)
      } else {
        whole.append(next)
      }
    }
    return whole
  }

  private static func belongs(_ next: Sleep, to night: Sleep, calendar: Calendar) -> Bool {
    calendar.component(.hour, from: next.start) < Numbers.evening
      || Numbers.byDay.contains(calendar.component(.hour, from: night.start))
        && next.length < night.length
  }

  private static func isNight(_ sleep: Sleep, in calendar: Calendar) -> Bool {
    guard sleep.length >= Numbers.shortestNight, sleep.length <= Numbers.longestNight else {
      return false
    }
    let hour = calendar.component(.hour, from: sleep.start)
    return !Numbers.afternoon.contains(hour) || sleep.length >= Numbers.afternoonNight
  }

  /// Records that overlap are one sleep, seen by several. One of them is believed whole, because
  /// mixing two gives times that neither saw.
  private static func once(_ sleeps: [Sleep]) -> [Sleep] {
    var seen: [[Sleep]] = []
    var reached = Date.distantPast
    let ordered = sleeps.sorted { ($0.start, $0.end, $0.source) < ($1.start, $1.end, $1.source) }
    for sleep in ordered {
      if sleep.start < reached {
        seen[seen.count - 1].append(sleep)
      } else {
        seen.append([sleep])
      }
      reached = max(reached, sleep.end)
    }
    return seen.compactMap(believed)
  }

  /// What someone typed, then a watch, then whoever saw the most.
  private static func believed(_ records: [Sleep]) -> Sleep? {
    func longest(_ among: [Sleep]) -> Sleep? {
      among.max { ($0.length, $1.source) < ($1.length, $0.source) }
    }
    if let typed = longest(records.filter(\.typed)) { return typed }
    let most = longest(records)
    if let most, let watch = longest(records.filter(\.watch)),
      watch.length >= most.length * Numbers.watchCovers
    {
      return watch
    }
    return most
  }
}

/// One sleep as one writer saw it.
struct Sleep {
  var start: Date
  var end: Date
  let zone: String
  let source: String
  let typed: Bool
  var watch: Bool
  var length: TimeInterval { end.timeIntervalSince(start) }

  mutating func take(_ other: Sleep) {
    end = max(end, other.end)
    watch = watch || other.watch
  }
}
