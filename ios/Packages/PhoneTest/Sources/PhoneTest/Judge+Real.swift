import Foundation

/// The questions asked of the lock the app ships.
extension Judge {
  /// What the first look found, before anything was changed by hand, and what the person compared.
  static func carried(_ entries: [Entry]) -> Verdict {
    let looks = kind(entries, "carried.seen")
    guard let first = looks.first else {
      return Verdict(.carried, .cantTell, "not looked at yet")
    }
    func answer(_ asked: String) -> Bool? {
      kind(entries, "carried.answer").last { $0.fields["asked"] == asked }?.flag("yes")
    }
    let daytime = first.number("daytime") ?? 0
    let running = first.number("daytimeOn") ?? 0
    var seen = ["\(first.number("apps") ?? 0) apps"]
    seen.append(
      daytime == 0
        ? "no daytime lock to check"
        : running == 0 ? "daytime locks arrived off" : "\(running) daytime locks arrived on")
    if first.flag("setUp") != true { seen.append("the lock isn't set up") }
    let times = answer("times")
    let apps = answer("apps")
    for (name, said) in [("times", times), ("apps", apps)] {
      seen.append(said.map { "\(name) \($0 ? "the same" : "changed")" } ?? "\(name) not compared")
    }
    let words = seen.joined(separator: ", ")
    if first.flag("setUp") != true || running > 0 || times == false || apps == false {
      return Verdict(.carried, .fail, words)
    }
    return Verdict(.carried, times == true && apps == true ? .pass : .cantTell, words)
  }

  static func urgent(_ entries: [Entry]) -> Verdict {
    let tries = kind(entries, "urgent.try")
    let shut =
      tries.filter { $0.flag("opened") == false }.count + kind(entries, "urgent.blocked").count
    let waited = tries.contains { $0.fields["before"] == "waiting" }
    var seen = "\(tries.count) of \(Limits.urgentTries) tries, \(shut) stayed shut"
    if !waited { seen += ", none yet during the wait" }
    if shut > 0 { return Verdict(.urgent, .fail, seen) }
    let enough = tries.count >= Limits.urgentTries && waited
    return Verdict(.urgent, enough ? .pass : .cantTell, seen)
  }

  /// A night counts when the app was closed around both its moments. One wrong night, or one "no"
  /// from the person, fails.
  static func onTime(_ entries: [Entry], opened: [Date]) -> Verdict {
    guard let began = kind(entries, "ontime.begin").first?.at else {
      return Verdict(.ontime, .cantTell, "not started")
    }
    // The last record of each night.
    let nights = Dictionary(
      kind(entries, "ontime.night").compactMap { entry in
        entry.fields["night"].map { ($0, entry) }
      }, uniquingKeysWith: { _, newer in newer }
    ).values
    var good = 0
    var bad = 0
    var openedThen = 0
    for night in nights {
      guard let lock = night.fields["lockAt"].flatMap(Entry.date),
        let unlock = night.fields["unlockAt"].flatMap(Entry.date), lock > began
      else { continue }
      let start = night.fields["start"] ?? ""
      let end = night.fields["end"] ?? ""
      // A lock that never came, or came late, is wrong whether or not the app was open.
      if ["late", "never"].contains(start) || end == "late" {
        bad += 1
      } else if opened.contains(where: { at in
        [lock, unlock].contains { abs(at.timeIntervalSince($0)) <= Limits.closedSeconds }
      }) {
        openedThen += 1
      } else if ["onTime", "firstUse"].contains(start) && end == "onTime" {
        good += 1
      }
    }
    let answers = kind(entries, "ontime.answer")
    let no = answers.filter { $0.flag("yes") == false }.count
    let confirmed = ["blocked", "opened"].allSatisfy { asked in
      answers.contains { $0.fields["asked"] == asked && $0.flag("yes") == true }
    }
    var seen = "\(good) of \(Limits.onTimeNights) nights on time, \(bad) not on time"
    if openedThen > 0 { seen += ", \(openedThen) not counted: the app was open" }
    if no > 0 { seen += ", you saw it go wrong \(no) times" }
    if !confirmed { seen += ", not yet confirmed by you both ways" }
    if bad > 0 || no > 0 { return Verdict(.ontime, .fail, seen) }
    let enough = good >= Limits.onTimeNights && confirmed
    return Verdict(.ontime, enough ? .pass : .cantTell, seen)
  }

  static func erase(_ entries: [Entry]) -> Verdict {
    guard let done = kind(entries, "erase.done").last else {
      return Verdict(.erase, .cantTell, "not deleted yet")
    }
    let later = kind(entries, "erase.answer").filter { $0.at >= done.at }
    func answer(_ asked: String) -> Bool? {
      later.last { $0.fields["asked"] == asked }?.flag("yes")
    }
    let clean = done.flag("clean") == true
    let opened = answer("opened")
    let locked = answer("lockedLater")
    let seen = [
      clean ? "the app forgot everything" : "something was left in the app",
      opened.map { $0 ? "your apps opened" : "an app stayed shut" } ?? "not said if apps opened",
      locked.map { $0 ? "something locked later" : "nothing locked later" }
        ?? "not said what happened at the next lock time",
    ].joined(separator: ", ")
    if !clean || opened == false || locked == true { return Verdict(.erase, .fail, seen) }
    let all = opened == true && locked == false
    return Verdict(.erase, all ? .pass : .cantTell, seen)
  }
}
