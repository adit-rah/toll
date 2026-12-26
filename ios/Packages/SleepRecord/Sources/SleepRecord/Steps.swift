import Foundation
import Promises

/// One record of steps as Health holds it.
public struct StepSample: Sendable, Equatable {
  public var start: Date
  public var end: Date
  public var count: Double
  public var device: SleepSample.Device
  /// The app or device that counted, so that two counting the same steps aren't added together.
  public var source: String
  /// The time zone it was recorded in, when the writer said.
  public var zone: String?

  public init(
    start: Date, end: Date, count: Double, device: SleepSample.Device = .other, source: String,
    zone: String? = nil
  ) {
    self.start = start
    self.end = end
    self.count = count
    self.device = device
    self.source = source
    self.zone = zone
  }
}

/// Nights read from when steps stopped and started: the long quiet between the last steps of an
/// evening and getting up. Steps stopping isn't falling asleep, and a phone on a table is as quiet
/// as a sleeper, so a night with two readings is left out.
public enum Steps {
  /// At most one a night, oldest first.
  public static func read(_ samples: [StepSample], phone: ZoneLog, now: Date) -> [SleepDay] {
    let usable = samples.filter { $0.count > 0 && $0.end >= $0.start && $0.end <= now }
      .sorted { ($0.start, $0.end, $0.source) < ($1.start, $1.end, $1.source) }
    let blurred = usable.filter {
      $0.end.timeIntervalSince($0.start) > Numbers.longestWalkRecord
    }
    let walks = walks(
      usable.filter { $0.end.timeIntervalSince($0.start) <= Numbers.longestWalkRecord })
    let all = quiets(walks)
    var calendars: [String: Calendar] = [:]
    var nights: [Night: [(length: TimeInterval, day: SleepDay?)]] = [:]
    for quiet in all {
      let length = quiet.end.timeIntervalSince(quiet.start)
      guard length >= Numbers.shortestNight,
        let name = quiet.zone ?? phone.zone(at: quiet.start),
        let zone = TimeZone(identifier: name)
      else { continue }
      var calendar = calendars[name] ?? Calendar(identifier: .gregorian)
      calendar.timeZone = zone
      calendars[name] = calendar
      let byDay = Numbers.byDay.contains(calendar.component(.hour, from: quiet.start))
      // By day it's a phone left somewhere, unless its owner was up all night.
      if byDay,
        all.contains(where: {
          $0.end <= quiet.start && quiet.start.timeIntervalSince($0.end) < Numbers.upAllNight
            && $0.end.timeIntervalSince($0.start) >= Numbers.shortestNight
        })
      {
        continue
      }
      let dayBefore = quiet.start.addingTimeInterval(-86_400)
      let taken = walks.filter { $0.end > dayBefore && $0.start < quiet.start }
        .reduce(0) { $0 + $1.count }
      let sameZone = (quiet.endZone ?? phone.zone(at: quiet.end)) == name
      let sure =
        !quiet.doubtful && sameZone && length <= Numbers.longestNight && taken >= Numbers.carried
        && !blurred.contains { $0.start < quiet.end && quiet.start < $0.end }
      // An unsure quiet still counts against the others of its night.
      nights[Night(containing: quiet.start, in: calendar), default: []].append(
        (length, sure ? day(quiet, name) : nil))
    }
    return nights.values.compactMap { found -> SleepDay? in
      guard let longest = found.max(by: { $0.length < $1.length }),
        found.filter({ $0.length >= longest.length * Numbers.rival }).count == 1
      else { return nil }
      return longest.day
    }.sorted { $0.asleep < $1.asleep }
  }

  private static func day(_ quiet: Quiet, _ zone: String) -> SleepDay {
    SleepDay(asleep: quiet.start, wake: quiet.end, zone: zone, from: .steps)
  }

  private struct Walk {
    let start: Date
    var end: Date
    var counts: [String: Double]
    let zone: String?
    var endZone: String?
    /// Two counting the same steps see one walk, so the larger count stands.
    var count: Double { counts.values.max() ?? 0 }
  }

  private struct Quiet {
    let start: Date
    let end: Date
    let zone: String?
    let endZone: String?
    let doubtful: Bool
  }

  private static func walks(_ samples: [StepSample]) -> [Walk] {
    var walks: [Walk] = []
    for sample in samples {
      if let last = walks.last, sample.start.timeIntervalSince(last.end) < Numbers.sameWalk {
        let index = walks.count - 1
        walks[index].counts[sample.source, default: 0] += sample.count
        if sample.end >= last.end {
          walks[index].end = sample.end
          walks[index].endZone = sample.zone
        }
      } else {
        walks.append(
          Walk(
            start: sample.start, end: sample.end, counts: [sample.source: sample.count],
            zone: sample.zone, endZone: sample.zone))
      }
    }
    return walks
  }

  /// The stretches without someone up and about. A few steps, or a short walk and back to bed,
  /// don't end one once it's long.
  private static func quiets(_ walks: [Walk]) -> [Quiet] {
    guard var last = walks.first else { return [] }
    var quiets: [Quiet] = []
    var doubtful = false
    var tripped: Date?
    var passed = false
    for (index, walk) in walks.enumerated().dropFirst() {
      let before = walk.start.timeIntervalSince(last.end)
      var soon = 0.0
      for next in walks[index...] {
        guard next.start.timeIntervalSince(walk.start) < Numbers.gettingUpIn else { break }
        soon += next.count
      }
      let few = soon < Numbers.gettingUp
      let after =
        index + 1 < walks.count ? walks[index + 1].start.timeIntervalSince(walk.end) : 0
      let trip =
        walk.end.timeIntervalSince(walk.start) <= Numbers.tripLength
        && soon <= Numbers.tripSteps && after >= Numbers.backDown
      if few || trip, before > Numbers.stillEvening {
        if before >= Numbers.shortestNight {
          if !few { tripped = walk.end }
          passed = true
          continue
        }
        doubtful = true
      }
      // A short walk and then not long in bed may have been getting up.
      if let tripped, walk.start.timeIntervalSince(tripped) < Numbers.shortestNight {
        doubtful = true
      }
      quiets.append(
        Quiet(
          start: last.end, end: walk.start, zone: last.endZone, endZone: walk.zone,
          doubtful: doubtful
            || passed
              && walk.start.timeIntervalSince(last.end)
                > Numbers.longestBroken
        ))
      // What was doubted about where this quiet began belongs to the next one only if it began
      // one.
      doubtful = before > Numbers.stillEvening && (few || trip)
      tripped = nil
      passed = false
      last = walk
    }
    return quiets
  }
}
