import Foundation

/// What the app and the monitor read by the way, with nobody asked: the wall clock beside a count
/// that runs through sleep and ignores the clock, and what iPhone said about the lock then.
extension Judge {
  private static func readings(_ entries: [Entry]) -> [Entry] {
    entries.filter { $0.kind == "seen.app" || $0.kind == "seen.wake" }
  }

  static func clockMoves(_ entries: [Entry]) -> Verdict {
    var back: [Int] = []
    var forward = 0
    var byHand = 0
    var count = 0
    // The app and the monitor each know whether the phone restarted since their own last reading.
    for source in ["seen.app", "seen.wake"] {
      let mine = kind(entries, source)
      count += mine.count
      for (before, after) in zip(mine, mine.dropFirst()) where after.flag("same") == true {
        guard let wall = before.number("wallms"), let cont = before.number("contms"),
          let wallNow = after.number("wallms"), let contNow = after.number("contms")
        else { continue }
        let moved = (wallNow - wall) - (contNow - cont)
        if abs(moved) >= 3_600_000 {
          byHand += 1
        } else if moved <= -500 {
          back.append(-moved)
        } else if moved >= 500 {
          forward += 1
        }
      }
    }
    let largest = Double(back.max() ?? 0) / 1000
    let words =
      "\(count) readings: set back \(back.count) times, at most \(largest) s; set on \(forward) times; "
      + "\(byHand) jumps of an hour or more"
    return Verdict(.clockMoves, count >= Limits.readings ? .pass : .cantTell, words)
  }

  static func timerList(_ entries: [Entry]) -> Verdict {
    let wakes = kind(entries, "seen.wake")
    let empty = wakes.filter { $0.number("timers") == 0 }.count
    let missing = wakes.filter { $0.flag("listed") == false }.count
    let words =
      "\(wakes.count) wakes: \(empty) with an empty list, \(missing) without the one that woke"
    if empty > 0 { return Verdict(.timerList, .fail, words) }
    return Verdict(.timerList, wakes.count >= Limits.wakes ? .pass : .cantTell, words)
  }

  /// Whether a timer woke the lock after an update or a new time zone, before anyone opened the app.
  static func wakesAfter(_ entries: [Entry]) -> Verdict {
    let all = readings(entries)
    var seen: [String] = []
    var woke = true
    for (field, name) in [("os", "update"), ("tz", "time zone change")] {
      for (index, now) in all.enumerated().dropFirst() {
        guard let value = now.fields[field], value != all[index - 1].fields[field] else { continue }
        let first = now.kind == "seen.wake"
        woke = woke && first
        seen.append(
          "\(name): \(first ? "woken before the app was opened" : "the app was opened first")")
      }
    }
    if seen.isEmpty { return Verdict(.wakesAfter, .cantTell, "no update or new time zone seen") }
    return Verdict(.wakesAfter, woke ? .pass : .cantTell, seen.joined(separator: "; "))
  }

  static func accessOff(_ entries: [Entry]) -> Verdict {
    let apps = kind(entries, "seen.app")
    guard let off = apps.firstIndex(where: { $0.flag("access") == false }) else {
      return Verdict(.accessOff, .cantTell, "Screen Time access never seen off")
    }
    let before = apps[..<off].last?.number("shut") ?? 0
    let read = apps[off].number("shut") ?? 0
    return Verdict(
      .accessOff, before > 0 ? .pass : .cantTell,
      "with access off the app read \(read) shields shut, \(before) just before")
  }

  /// The wakes after the clock was set to the night it goes back.
  static func clocksBack(_ entries: [Entry]) -> Verdict {
    guard let begin = entries.lastIndex(where: { $0.kind == "clocksBack.begin" }) else {
      return Verdict(.clocksBack, .cantTell, "not started")
    }
    let wakes = entries[begin...].filter { $0.kind == "seen.wake" && $0.fields["name"] == "night" }
    guard let start = wakes.first(where: { $0.fields["edge"] == "start" }) else {
      return Verdict(.clocksBack, .cantTell, "no lock has started since")
    }
    func minutes(_ edge: String) -> (real: Int, clock: Int)? {
      guard let wake = wakes.first(where: { $0.fields["edge"] == edge }),
        let cont = wake.number("contms"), let from = start.number("contms"),
        let wall = wake.number("wallms"), let then = start.number("wallms"),
        let zone = wake.number("tz"), let zoneThen = start.number("tz")
      else { return nil }
      return ((cont - from) / 60_000, (wall - then) / 60_000 + zone - zoneThen)
    }
    let words = ["warning", "end"].map { edge in
      minutes(edge).map { "\(edge) after \($0.real) real minutes, \($0.clock) by the clock" }
        ?? "no \(edge) yet"
    }.joined(separator: "; ")
    guard let end = minutes("end") else { return Verdict(.clocksBack, .cantTell, words) }
    let held = end.real > Limits.clocksBackLock + Limits.lateMinutes
    return Verdict(.clocksBack, held ? .fail : .pass, words)
  }

  static func reinstall(_ entries: [Entry]) -> Verdict {
    guard let look = kind(entries, "reinstall.look").first else {
      return Verdict(.reinstall, .cantTell, "not looked at yet")
    }
    let timers = look.number("timers") ?? 0
    let shut = look.number("shut") ?? 0
    let words = "after installing again: \(timers) timers, \(shut) shields shut"
    // Shut with nothing left to open it is the one bad answer.
    return Verdict(.reinstall, shut > 0 && timers == 0 ? .fail : .pass, words)
  }
}
