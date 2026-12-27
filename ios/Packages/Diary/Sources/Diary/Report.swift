import Foundation
import Promises
import SavedFiles

/// How things stand, for the top of the report.
public struct StateNow: Sendable {
  var app: String
  var iOS: String
  var up: [String]
  var off: [String]
  var standingIn: [String]
  var files: [FileLook]
  var snapshot: Snapshot

  /// `up`, `off` and `standingIn` are the app's own names for its parts.
  public init(
    app: String, iOS: String, up: [String], off: [String], standingIn: [String],
    files: [FileLook], snapshot: Snapshot
  ) {
    self.app = app
    self.iOS = iOS
    self.up = up
    self.off = off
    self.standingIn = standingIn
    self.files = files
    self.snapshot = snapshot
  }

  func lines(_ names: inout Names) -> [String] {
    let when = When(snapshot.calendar)
    func list(_ names: [String]) -> String {
      names.isEmpty ? "none" : names.sorted().joined(separator: ", ")
    }
    let allowed = snapshot.allowed.sorted { $0.key.rawValue < $1.key.rawValue }.map {
      "\(names.question($0.key)) \($0.value ? "yes" : "no")"
    }
    return [
      "Version \(app), iOS \(iOS)",
      "Taken \(when.day(snapshot.now)) \(when.time(snapshot.now)), clock \(when.offset(snapshot.now))",
      "Lock: \(lock(when))",
      "Usual lock, from Sunday: \(usual)",
      "Allowed: \(list(allowed))",
      "Parts in use: \(list(up))",
      "Parts off: \(list(off))",
      "Stand-ins: \(list(standingIn))",
    ] + faults(&names) + FileLook.lines(files, &names)
  }

  /// Why it's paused is nobody's business, and an app's or a daytime lock's name isn't in it either.
  private func lock(_ when: When) -> String {
    let lock = snapshot.lock
    var state = Quiet.caseName(lock.state)
    if case .broken(let why) = lock.state { state += " (\(why.rawValue))" }
    if case .notSetUp(let missing) = lock.state { state += " (no \(missing.rawValue))" }
    let span = lock.span.map {
      "\(when.day($0.lock)) \(when.time($0.lock)) to \(when.day($0.unlock)) \(when.time($0.unlock))"
    }
    return "\(state), \(lock.apps) apps, \(span ?? "no times")"
      + (lock.hasNoTimerToLock ? ", no timer to lock again" : "")
  }

  /// By the evening's weekday. Tonight's own hours are in the line above it.
  private var usual: String {
    guard let usual = snapshot.usual else { return "not known" }
    func short(_ time: TimeOfDay) -> String { When.two(time.hour) + ":" + When.two(time.minute) }
    return (1...7).map { day in
      usual.byWeekday[day].map { "\(short($0.lock))-\(short($0.unlock))" } ?? "none"
    }.joined(separator: ", ")
  }

  private func faults(_ names: inout Names) -> [String] {
    (snapshot.snag?.events ?? []).map { event in
      [
        "Fault: \(event.what)", event.file.map { names.file($0) }, event.error,
        "\(event.times) times",
      ]
      .compactMap { $0 }.joined(separator: ", ")
    }
  }
}

extension Diary {
  /// The whole report, as plain text to paste.
  public func report(_ now: StateNow) -> String {
    var (names, count) = (state.withLock { $0.names }, Count())
    let (kept, dropped) = lines()
    let steps = Self.steps(kept, When(now.snapshot.calendar), lastIsNow: true, &count)
    let run = Run.all(in: kept).count - 1
    let state = now.lines(&names).map { count.again($0, run: run) }
    let missing = dropped > 0 ? ", \(dropped) before them are gone" : ""
    return
      (["WHAT HAPPENED"] + state + ["", "The last \(kept.count) steps\(missing):"] + steps)
      .joined(separator: "\n")
  }

  /// For the bare page, where nothing of the app runs: only what earlier runs left in the file. It reads
  /// that one file and nothing else.
  public static func reportOfEarlierRuns(
    app: String, iOS: String, in folder: URL, _ disk: any Disk, at now: Date, _ calendar: Calendar
  ) -> String {
    let when = When(calendar)
    let kept = DiaryFile.read(in: folder, disk).suffix(most)
    var count = Count()
    return
      ([
        "WHAT HAPPENED", "Version \(app), iOS \(iOS)",
        "Taken \(when.day(now)) \(when.time(now)), clock \(when.offset(now))",
        "The app didn't open, so how things stand isn't here.", "",
        "The last \(kept.count) steps:",
      ] + steps(Array(kept), when, lastIsNow: false, &count)).joined(separator: "\n")
  }

  /// Each run of the app by itself, the oldest first.
  private static func steps(
    _ lines: [Line], _ when: When, lastIsNow: Bool, _ count: inout Count
  ) -> [String] {
    let runs = Run.all(in: lines, &count)
    return runs.enumerated().flatMap { index, run in
      let isNow = lastIsNow && index == runs.count - 1
      let ending = run.ending.map { ", \($0)" } ?? ""
      var said = index > 0 ? [""] : []
      said.append(isNow ? "This run:" : "An earlier run\(ending):")
      var day = ""
      for line in run.lines {
        if when.day(line.at) != day {
          day = when.day(line.at)
          said.append(day)
        }
        said.append("\(when.time(line.at)) \(line.said)")
      }
      return said
    }
  }
}

/// Days and times that read the same whatever the phone's language.
struct When {
  private let calendar: Calendar

  init(_ calendar: Calendar) {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = calendar.timeZone
    self.calendar = gregorian
  }

  func day(_ date: Date) -> String {
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    return "\(parts.year ?? 0)-\(Self.two(parts.month))-\(Self.two(parts.day))"
  }

  func time(_ date: Date) -> String {
    let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
    return "\(Self.two(parts.hour)):\(Self.two(parts.minute)):\(Self.two(parts.second))"
  }

  /// How far the clock is from UTC, and not the name of the zone, which is a place.
  func offset(_ date: Date) -> String {
    let minutes = calendar.timeZone.secondsFromGMT(for: date) / 60
    return "\(minutes < 0 ? "-" : "+")\(Self.two(abs(minutes) / 60)):\(Self.two(abs(minutes) % 60))"
  }

  static func two(_ number: Int?) -> String {
    let number = number ?? 0
    return number < 10 ? "0\(number)" : "\(number)"
  }
}
