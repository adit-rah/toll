import Foundation
import Promises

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

  var lines: [String] {
    let when = When(snapshot.calendar)
    func list(_ names: [String]) -> String {
      names.isEmpty ? "none" : names.sorted().joined(separator: ", ")
    }
    let allowed = snapshot.allowed.map { "\($0.key.rawValue) \($0.value ? "yes" : "no")" }
    return [
      "Version \(app), iOS \(iOS)",
      "Taken \(when.day(snapshot.now)) \(when.time(snapshot.now)), clock \(when.offset(snapshot.now))",
      "Lock: \(lock(when))",
      "Usual lock, from Sunday: \(usual)",
      "Allowed: \(list(allowed))",
      "Parts in use: \(list(up))",
      "Parts off: \(list(off))",
      "Stand-ins: \(list(standingIn))",
    ] + faults + FileLook.lines(files)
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

  private var faults: [String] {
    (snapshot.snag?.events ?? []).map { event in
      ["Fault: \(event.what)", event.file, event.error, "\(event.times) times"]
        .compactMap { $0 }.joined(separator: ", ")
    }
  }
}

extension Diary {
  /// The whole report, as plain text to paste.
  public func report(_ now: StateNow) -> String {
    let when = When(now.snapshot.calendar)
    let (kept, dropped) = lines()
    var steps: [String] = []
    var day = ""
    for line in kept {
      if when.day(line.at) != day {
        day = when.day(line.at)
        steps.append(day)
      }
      steps.append("\(when.time(line.at)) \(line.words)")
    }
    let missing = dropped > 0 ? ", \(dropped) before them are gone" : ""
    return
      (["WHAT HAPPENED"] + now.lines + ["", "The last \(kept.count) steps\(missing):"] + steps)
      .joined(separator: "\n")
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
