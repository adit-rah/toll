import Foundation

/// Reads the entries and says pass, fail or can't tell. A limit that wasn't reached is "can't tell",
/// and one thing that broke a limit is "fail" at once.
public enum Judge {
  public static func verdicts(_ entries: [Entry]) -> [Verdict] {
    Question.allCases.map { verdict($0, entries) }
  }

  public static func verdict(_ question: Question, _ entries: [Entry]) -> Verdict {
    let mine = entries.filter { $0.kind.hasPrefix(question.rawValue + ".") }
    if mine.isEmpty && !question.isQuiet { return Verdict(question, .cantTell, "not run") }
    switch question {
    case .setup: return setup(mine)
    case .carried: return carried(mine)
    case .reach: return reach(mine)
    case .clocksBack: return clocksBack(entries)
    case .reinstall: return reinstall(mine)
    case .clockMoves: return clockMoves(entries)
    case .timerList: return timerList(entries)
    case .wakesAfter: return wakesAfter(entries)
    case .accessOff: return accessOff(entries)
    case .urgent: return urgent(mine)
    // Whether the app was closed is read from its own entries.
    case .ontime: return onTime(mine, opened: kind(entries, "app.opened").map(\.at))
    case .erase: return erase(mine)
    case .alarms: return alarms(mine)
    case .note: return note(mine)
    case .link: return link(mine)
    case .health: return health(mine)
    case .daylight: return daylight(mine)
    case .place: return place(mine)
    case .widget: return widget(mine)
    case .refresh: return refresh(mine)
    case .five: return five(mine)
    case .update: return update(mine)
    case .app: return app(mine)
    case .delete: return delete(mine)
    case .calls: return calls(mine)
    case .memory: return memory(mine)
    }
  }

  static func kind(_ entries: [Entry], _ kind: String) -> [Entry] {
    entries.filter { $0.kind == kind }
  }

  /// The newest answer for each thing checked.
  private static func setup(_ entries: [Entry]) -> Verdict {
    let newest = Dictionary(entries.map { ($0.kind, $0) }, uniquingKeysWith: { _, new in new })
    let answers = newest.values.compactMap { entry in
      entry.fields["answer"].map {
        (name: String(entry.kind.dropFirst(6)), answer: $0, entry: entry)
      }
    }.sorted { $0.name < $1.name }
    let seen = answers.map { one in
      let why = one.answer == "yes" ? "" : one.entry.fields["text"].map { " (\($0))" } ?? ""
      return "\(one.name): \(one.answer)\(why)"
    }.joined(separator: "; ")
    if answers.contains(where: { $0.answer == "no" }) { return Verdict(.setup, .fail, seen) }
    let all = !answers.isEmpty && answers.allSatisfy { $0.answer == "yes" }
    return Verdict(.setup, all ? .pass : .cantTell, seen)
  }

  private static func alarms(_ entries: [Entry]) -> Verdict {
    let stopped = kind(entries, "alarms.stopped")
    let bad = kind(entries, "alarms.rangLate").count + kind(entries, "alarms.didNotRing").count
    let onTime = Set(
      stopped.filter { ($0.number("after") ?? .max) <= Limits.alarmStopSeconds }
        .compactMap { $0.fields["alarm"] })
    let slow = stopped.count - onTime.count
    // A tap on "rang on time" counts where iPhone didn't write the Stop down, never both.
    let good = max(onTime.count, kind(entries, "alarms.rangOnTime").count)
    let seen =
      "\(good) of \(Limits.alarms) stopped within \(Limits.alarmStopSeconds) s, "
      + "\(max(slow, 0)) stopped later, \(bad) late or silent"
    if bad > 0 { return Verdict(.alarms, .fail, seen) }
    return Verdict(.alarms, good >= Limits.alarms ? .pass : .cantTell, seen)
  }

  private static func note(_ entries: [Entry]) -> Verdict {
    let answers = kind(entries, "note.answer")
    let lit = answers.filter { $0.flag("lit") == true }.count
    let dark = answers.filter { $0.flag("lit") == false }.count
    let seen = "screen stayed dark \(dark) times, lit \(lit) times"
    if lit > 0 { return Verdict(.note, .fail, seen) }
    return Verdict(.note, dark >= Limits.quietNotes ? .pass : .cantTell, seen)
  }

  private static func link(_ entries: [Entry]) -> Verdict {
    let opened = kind(entries, "link.opened")
    let whole = opened.filter { $0.flag("after") == true }.count
    let seen = "opened \(opened.count) times, the part after # arrived \(whole) times"
    if opened.isEmpty { return Verdict(.link, .cantTell, seen) }
    return Verdict(.link, whole == opened.count ? .pass : .fail, seen)
  }

  private static func health(_ entries: [Entry]) -> Verdict {
    let locked = kind(entries, "health.whileLocked")
    let after = kind(entries, "health.unlocked")
    let refused = locked.filter { $0.fields["read"] == "refused" }.count
    let readAfter = after.filter { $0.fields["read"] == "ok" }.count
    let seen =
      "locked: \(locked.map { $0.fields["read"] ?? "?" }.joined(separator: ",")); "
      + "after unlocking: \(after.map { $0.fields["read"] ?? "?" }.joined(separator: ","))"
    if after.contains(where: { $0.fields["read"] != "ok" }) { return Verdict(.health, .fail, seen) }
    return Verdict(.health, refused > 0 && readAfter > 0 ? .pass : .cantTell, seen)
  }

  private static func daylight(_ entries: [Entry]) -> Verdict {
    let minutes = kind(entries, "daylight.arrived").compactMap { $0.number("minutes") }
    let seen =
      minutes.isEmpty
      ? "no daylight has arrived (it takes a watch)"
      : "arrived after \(minutes.map(String.init).joined(separator: ", ")) min"
    return Verdict(.daylight, minutes.isEmpty ? .cantTell : .pass, seen)
  }

  private static func place(_ entries: [Entry]) -> Verdict {
    let walks = entries.filter { $0.kind == "place.left" || $0.kind == "place.came" }
    let came = walks.filter { $0.kind == "place.came" }.count
    let left = walks.count - came
    // Two arrivals with no leaving between them means one was missed.
    let missed = zip(walks, walks.dropFirst()).filter { $0.kind == $1.kind }.count
    let closed = walks.filter { $0.flag("closed") == true }.count
    let permission = kind(entries, "place.set").last?.fields["permission"] ?? "?"
    let seen =
      "left \(left), came back \(came), missed \(missed), app closed \(closed) times, "
      + "permission \(permission)"
    if missed > 1 { return Verdict(.place, .fail, seen) }
    let enough = came >= Limits.placeWalks && left >= Limits.placeWalks && closed > 0
    return Verdict(.place, enough && missed == 0 ? .pass : .cantTell, seen)
  }
}
