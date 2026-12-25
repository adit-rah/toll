extension Judge {
  static func widget(_ entries: [Entry]) -> Verdict {
    // The widget's other buttons write here too, and only Lock now should leave apps locked.
    let taps = kind(entries, "widget.tap").filter { ($0.fields["asked"] ?? "lockNow") == "lockNow" }
    let nothing = kind(entries, "widget.nothing").count
    let failed =
      nothing + kind(entries, "widget.slow").count
      + taps.filter {
        $0.flag("locked") == false || ($0.number("ms") ?? 0) > Limits.widgetSlowMilliseconds
      }.count
    let count = taps.count + nothing
    let closed = taps.filter { $0.flag("closed") == true }.count
    // Uptime counts from the last start, so a tap with less of it than the one before came after one.
    let uptimes = taps.compactMap { $0.number("uptime") }
    let restarted = zip(uptimes, uptimes.dropFirst()).filter { $1 < $0 }.count
    let seen =
      "\(count) of \(Limits.widgetTaps) taps, \(failed) failed, \(closed) with the app closed, "
      + "\(restarted) first after a restart"
    if failed > Limits.widgetFailures { return Verdict(.widget, .fail, seen) }
    let enough = count >= Limits.widgetTaps && closed > 0 && restarted > 0
    return Verdict(.widget, enough ? .pass : .cantTell, seen)
  }

  static func refresh(_ entries: [Entry]) -> Verdict {
    let seconds = kind(entries, "refresh.drawn").compactMap { $0.number("after") }
    let slow = seconds.filter { $0 > Limits.refreshSeconds }.count
    let seen =
      "\(seconds.count) of \(Limits.refreshes) redraws, \(slow) over \(Limits.refreshSeconds) s, "
      + "slowest \(seconds.max() ?? 0) s"
    if slow > 0 { return Verdict(.refresh, .fail, seen) }
    return Verdict(.refresh, seconds.count >= Limits.refreshes ? .pass : .cantTell, seen)
  }

  static func five(_ entries: [Entry]) -> Verdict {
    let locked = kind(entries, "five.locked")
    let missed = kind(entries, "five.missed").count
    let late = locked.filter { ($0.number("late") ?? 0) > Limits.lateSeconds }.count
    let onTime = locked.filter { ($0.number("late") ?? .max) <= Limits.fiveOnTimeSeconds }
    let restarted = onTime.filter { $0.flag("restarted") == true }.count
    let seen =
      "\(onTime.count) of \(Limits.fiveTimes) locked again on time, \(late) late, \(missed) never, "
      + "\(restarted) after a restart"
    if late + missed > 0 { return Verdict(.five, .fail, seen) }
    let enough = onTime.count >= Limits.fiveTimes && restarted > 0
    return Verdict(.five, enough ? .pass : .cantTell, seen)
  }

  /// Judged on the newest lock that had a different build installed while it ran.
  static func update(_ entries: [Entry]) -> Verdict {
    let opened = kind(entries, "update.opened")
    let installed = opened.filter { $0.flag("running") == true && $0.flag("updated") == true }
    let opens = opened.filter { $0.flag("running") == false && $0.flag("locked") == true }
    let stuck = opens.filter { ($0.number("over") ?? 0) > Limits.lateSeconds }.count
    let dropped = installed.filter { $0.flag("locked") == false }.count
    let late = kind(entries, "update.unlocked").compactMap { $0.number("late") }
    let seen =
      "updated during a lock \(installed.count) times, found open \(dropped), still locked after "
      + "the time \(stuck), unlocked \(late.map { "\($0) s" }.joined(separator: ",")) after"
    if dropped + stuck > 0 { return Verdict(.update, .fail, seen) }
    let onTime = !late.isEmpty && late.allSatisfy { $0 <= Limits.lateSeconds }
    return Verdict(.update, !installed.isEmpty && onTime ? .pass : .cantTell, seen)
  }

  /// A label stands for one sealed ticket. More labels than apps opened means a ticket changed.
  static func app(_ entries: [Entry]) -> Verdict {
    let taps = kind(entries, "app.tap")
    let groups = taps.filter { $0.fields["handed"] == "group" }.count
    var seenIn: [String: Set<String>] = [:]
    for tap in taps where tap.fields["handed"] == "app" {
      let start = "\(tap.fields["build"] ?? "?")/\(tap.fields["boot"] ?? "?")"
      seenIn[tap.fields["label"] ?? "?", default: []].insert(start)
    }
    let kept = seenIn.values.filter { $0.count > 1 }.count
    let seen =
      "\(seenIn.count) different apps named, \(kept) the same after a restart or an update, "
      + "\(groups) taps gave only the group"
    if groups > 0 || seenIn.count > Limits.appsToOpen { return Verdict(.app, .fail, seen) }
    let enough = seenIn.count == Limits.appsToOpen && kept == Limits.appsToOpen
    return Verdict(.app, enough ? .pass : .cantTell, seen)
  }

  static func delete(_ entries: [Entry]) -> Verdict {
    let answers = kind(entries, "delete.answer")
    let ways = Set(answers.compactMap { $0.fields["how"] })
    let stuck = answers.filter { $0.flag("opened") == false }.count
    let seen =
      "tried \(ways.sorted().joined(separator: " and ")), apps stayed locked \(stuck) times"
    if stuck > 0 { return Verdict(.delete, .fail, seen) }
    return Verdict(.delete, ways.isSuperset(of: ["delete", "offload"]) ? .pass : .cantTell, seen)
  }

  static func calls(_ entries: [Entry]) -> Verdict {
    let phone = kind(entries, "calls.phone").last?.flag("rang")
    let chat = kind(entries, "calls.chat").last?.fields["did"]
    let seen =
      "phone call \(phone.map { $0 ? "rang" : "did not ring" } ?? "not tried"), "
      + "chat call: \(chat ?? "not tried")"
    if phone == false { return Verdict(.calls, .fail, seen) }
    return Verdict(.calls, phone == true && chat != nil ? .pass : .cantTell, seen)
  }

  /// A wake that was written down before the work and not after it was killed on the way.
  static func memory(_ entries: [Entry]) -> Verdict {
    let started = kind(entries, "memory.woke").count
    let ended = kind(entries, "memory.done")
    let free = ended.compactMap { $0.number("freeKB") }
    let seen =
      "\(ended.count) of \(started) wakes finished, least memory left \(free.min() ?? 0) KB"
    if ended.count < started { return Verdict(.memory, .fail, seen) }
    return Verdict(.memory, ended.count >= Limits.monitorWakes ? .pass : .cantTell, seen)
  }
}
