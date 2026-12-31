import Foundation
import Pages
import Promises
import Proof
import Testing

/// Dice that give the same life for the same number.
struct LifeDice: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

/// Setup, by tapping, as someone who wants everything.
let setupTaps: [PageInput] = [
  .tap("begin"), .tap("hang"), .choose("keeps", "losesTrack"),
  // These two put free time and tomorrow's tasks in the plan.
  .choose("keeps", "onlyFreeTime"), .choose("keeps", "cantStopThinking"), .tap("answered"),
  .tap("use"),
]

extension Someone {
  /// Goes on tapping the filled button until setup is over.
  func setUp(_ dice: inout LifeDice, from middle: Bool = false) async {
    for input in setupTaps where !middle { await act(input) }
    for _ in 0..<20 where pageID != .tonight {
      let ids = controls.compactMap { if case .tap(let id) = $0 { id } else { nil } }
      guard
        let id = [
          "choose", "often", "use", "start", "hang", "home", "answered", "continue", "next",
        ]
        .first(where: ids.contains) ?? (controls.isEmpty ? nil : ids.randomElement(using: &dice))
      else { break }
      await tap(id)
    }
  }
}

@MainActor struct LifeWatch {
  var found: [String: String] = [:]
  let seed: UInt64
  var fullLately = false
  var healthAnswered = false
  var opened: String?
  var shown: String?
  var answered: Set<String> = []
  var target: PageID?

  mutating func fail(_ what: String, _ someone: Someone) {
    guard found[what] == nil else { return }
    let tail = someone.trail.suffix(14).joined(separator: "\n      ")
    found[what] = "seed \(seed)\n      \(tail)\n    \(someone.describe())"
  }

  mutating func look(_ someone: Someone) {
    let status = someone.status
    let shut = someone.iPhone.isShut
    let allows = someone.iPhone.allows
    let words = someone.page?.shown ?? []
    if healthAnswered && !fullLately && words.contains("Do any of these apply to you?")
      && someone.pageID == .tonight
    {
      fail("health question offered again after it was answered", someone)
    }
    let tapped = someone.lastTapped == .tap("question") && someone.sentFrom == .tonight
    if someone.pageID == .tonight {
      opened = nil
      let line = words.last { $0.hasSuffix("?") }
      if let line, answered.contains(line), !fullLately {
        fail("asked again after an answer: \(line)", someone)
      }
      shown = line
    } else if tapped {
      opened = shown
      target = someone.pageID
    } else if let asked = opened, someone.lastSent, someone.sentFrom == target,
      "\(someone.lastTapped!)".hasPrefix("choose")
    {
      answered.insert(asked)
      opened = nil
    }
    if someone.pageID == .tonight, status.state == .open, !fullLately,
      words.contains("Apps lock at"),
      let span = status.span
    {
      let calendar = someone.iPhone.calendar
      // Morning or evening, "11 pm" with no day means the next one.
      let isLater =
        !calendar.isDate(span.lock, inSameDayAs: someone.now)
        && calendar.component(.hour, from: span.lock) >= 12
      let at = words.firstIndex(of: "Apps lock at") ?? 0
      let under = at + 2 < words.count ? words[at + 2] : ""
      let saysDay = !under.hasSuffix(" left")
      if isLater != saysDay
        && calendar.component(.hour, from: span.lock) != 0
      {
        someone.say(
          "the lock is \(Int(span.lock.timeIntervalSince(someone.now) / 60)) minutes away")
        fail(
          "home: lock is \(isLater ? "another day, no day said" : "tonight, a day is said")",
          someone)
      }
    }
    if someone.lastHealth { healthAnswered = true }
    if shut && !status.isLocked { fail("apps shut and status is \(name(status.state))", someone) }
    if !shut && status.isLocked && allows { fail("status locked, apps open", someone) }
    if case .overdue = status.state { fail("overdue with every timer fired", someone) }
    if case .due = status.state, !someone.iPhone.isFull {
      fail("due with every timer fired", someone)
    }
    if shut, let span = status.span, someone.now >= span.unlock {
      fail("shut past the unlock time", someone)
    }
    // With no room nothing may lock, and nothing may say or suggest that it has or will.
    if !shut && words.contains(where: { $0.contains("already locked") }) {
      fail("says already locked, apps open (\(name(status.state)))", someone)
    }
    if case .broken = status.state, words.contains("Apps lock at") {
      fail("says apps lock at a time, lock broken", someone)
    }
    if shut, someone.lastTapped == .choose("need", "urgent"), someone.tappedAt == someone.now {
      fail("urgent left apps shut", someone)
    }
    guard let page = someone.page else { return fail("no page", someone) }
    var later = someone.host.snapshot()
    later.now.addTimeInterval(120)
    // With no room, a tab may have nothing to press: the other tabs are still there.
    if someone.controls.isEmpty && page.wayOut == nil && !(page.tab != nil && someone.iPhone.isFull)
      && (someone.journey.page(later)?.taps(at: later.now).isEmpty ?? true)
    {
      fail("dead end on \(page.id.rawValue)", someone)
    }
    if words.contains(where: { $0.hasPrefix("Apps locked until") }) && !shut {
      fail("\(page.id.rawValue) says locked, apps open (\(name(status.state)))", someone)
    }
    if words.contains("Apps lock at") && shut {
      fail("\(page.id.rawValue) says 'apps lock at' while shut", someone)
    }
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = someone.iPhone.calendar.timeZone
    format.dateFormat = "h:mm a"
    func written(_ date: Date) -> String {
      let text = format.string(from: date).lowercased()
      return text == "12:00 am" ? "midnight" : text == "12:00 pm" ? "noon" : text
    }
    func said(after heading: String) -> String? {
      guard let at = words.firstIndex(of: heading), at + 1 < words.count else { return nil }
      return words[at + 1]
    }
    if page.id == .tonight, let span = status.span {
      if let time = said(after: "Apps locked until"),
        time != written(span.unlock)
      {
        fail("home: locked until \(time), lock says another time", someone)
      }
      if let time = said(after: "Apps lock at"), status.state == .open,
        time != written(span.lock)
      {
        fail("home: locks at \(time), lock says another time", someone)
      }
    }
  }

  private func name(_ state: LockState) -> String {
    String("\(state)".prefix { $0 != "(" })
  }
}

/// `tells` hears how things stand after each step.
@MainActor func live(
  seed: UInt64, _ pace: Pace.Speed = .atOnce, tells: ((String) -> Void)? = nil
) async -> [String: String] {
  var dice = LifeDice(state: seed)
  let hour = [8, 15, 20, 22, 23, 2].randomElement(using: &dice) ?? 20
  let someone = Someone(hour: hour, minute: Int.random(in: 0..<60, using: &dice))
  someone.iPhone.setPace(pace)
  var watch = LifeWatch(seed: seed)
  await someone.launch()
  if Int.random(in: 0..<8, using: &dice) > 0 { await someone.setUp(&dice) }
  await someone.host.settled()
  watch.look(someone)
  let end = someone.now.addingTimeInterval(14 * 86_400)
  var steps = 0
  var fullUntil: Date?
  // What was chosen with no room may be gone at the next opening, however much later.
  var wasFull = false
  var fullEnded: Date?
  var nights: Set<Int> = []
  var pages: Set<String> = []
  while someone.now < end, steps < 600 {
    steps += 1
    switch Int.random(in: 0..<100, using: &dice) {
    case 0..<52:
      let taps = someone.controls.filter { !"\($0)".contains("delete") }
      if let input = taps.randomElement(using: &dice) {
        await someone.act(input)
      } else {
        someone.leave()
      }
    case 52..<60: if someone.page?.wayOut != nil { someone.leave() }
    case 60..<66:
      if someone.page?.tab != nil {
        let tab = [Page.Tab.tonight, .tonight, .sleep, .settings, .friends].randomElement(
          using: &dice)
        someone.show(tab ?? .tonight)
        someone.say("tab \(tab?.rawValue ?? "")")
      }
    case 66..<78:
      someone.wait(minutes: Int.random(in: 1...90, using: &dice))
      await someone.front()
    case 78..<86:
      someone.wait(
        till: [6, 7, 12, 18, 22, 23, 0].randomElement(using: &dice) ?? 7,
        Int.random(in: 0..<60, using: &dice))
      await someone.front()
    case 86..<92:
      let before = someone.kept
      await someone.launch()
      let after = someone.kept
      defer { wasFull = someone.iPhone.isFull }
      let differs = [
        ("times", before.usual != after.usual), ("rules", before.rules != after.rules),
        ("setup", before.setup != after.setup), ("apps", before.apps != after.apps),
        ("plan lines", before.lines != after.lines),
      ]
      for (name, isDifferent) in differs where isDifferent && !watch.fullLately && !wasFull {
        let detail =
          name == "setup"
          ? "\n\(String(describing: before.setup))\n\(String(describing: after.setup))" : ""
        watch.fail("\(name) is different after opening again", someone)
        if !detail.isEmpty { print("DIFF seed \(seed) \(detail)") }
      }
    case 92..<94:
      if Bool.random(using: &dice) {
        someone.iPhone.takeAwayScreenTime()
        someone.say("Screen Time taken away")
      } else {
        someone.iPhone.set { $0.allows = true }
        someone.say("Screen Time given back")
      }
      await someone.front()
    case 94..<95:
      someone.setClock(by: Double(Int.random(in: -12...12, using: &dice)) * 1800)
      await someone.front()
    case 95..<96:
      let zone = ["America/Toronto", "Europe/London", "Asia/Tokyo"].randomElement(using: &dice)
      someone.iPhone.set { $0.zone = zone ?? "" }
      someone.say("zone \(zone ?? "")")
      await someone.front()
    case 96..<99:
      someone.iPhone.set { $0.isFull = true }
      wasFull = true
      someone.say("disk full")
      fullUntil = someone.now.addingTimeInterval(4 * 3600)
    default: break
    }
    if let until = fullUntil, someone.now >= until {
      someone.iPhone.set { $0.isFull = false }
      someone.say("disk has room")
      // The next look.
      await someone.front()
      fullUntil = nil
      fullEnded = someone.now
    }
    watch.fullLately =
      fullUntil != nil || fullEnded.map { someone.now.timeIntervalSince($0) < 86_400 } ?? false
    // The page as the tap left it, and then as it stays. What comes next goes by the second: the first may
    // not have the lock's no yet, and a busy computer would give the same seed another life.
    watch.look(someone)
    await someone.host.settled()
    watch.look(someone)
    tells?("step \(steps)\n    \(someone.trail.last ?? "")\n  \(someone.describe())")
    if someone.status.isLocked { nights.insert(Int(someone.now.timeIntervalSince1970 / 86_400)) }
    pages.insert(someone.pageID.rawValue)
  }
  print(
    "LIFE \(seed) steps \(steps) nights \(nights.count) pages \(pages.sorted().joined(separator: " "))"
  )
  return watch.found
}

/// Run many with `LIVES=500 swift test --filter LifeTests`. A failure names its seed.
/// One at a time: whole lives beside each other keep the tests that measure time waiting.
@MainActor @Suite(.serialized) struct LifeTests {
  @Test func fourteenDaysAsSomeone() async {
    let environment = ProcessInfo.processInfo.environment
    let count = UInt64(environment["LIVES"] ?? "") ?? 1
    let first = UInt64(environment["SEED"] ?? "") ?? 1
    var found: [String: String] = [:]
    var times: [String: Int] = [:]
    for seed in first..<(first + count) {
      for (what, how) in await byItsOwnClock({ await live(seed: seed) }) {
        times[what, default: 0] += 1
        if found[what] == nil { found[what] = how }
      }
    }
    for (what, how) in found.sorted(by: { $0.key < $1.key }) {
      print("FAULT [\(times[what] ?? 0)] \(what)\n    \(how)")
    }
    #expect(found.isEmpty, "seeds \(first) to \(first + count - 1)")
  }
}
