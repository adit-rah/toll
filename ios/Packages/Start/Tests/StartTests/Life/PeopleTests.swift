import Foundation
import Pages
import Promises
import Testing

func changed(_ what: String) -> @MainActor (Sixty) async -> Void {
  { life in
    life.someone.open(PageID("something-changed"))
    await life.press(.tap(what))
    await life.follow(10)
  }
}

/// Sets the shift for two or three days of the week, and saves it, as the pages have it done.
@MainActor func newShifts(_ life: Sixty) async {
  await changed("shifts")(life)
  life.someone.open(PageID("shifts"))
  for day in ["2", "4", "7"].shuffled().prefix(2) where life.someone.controls.contains(.tap(day)) {
    await life.press(.tap(day))
    await life.press(.choose("kind", Bool.random() ? "night" : "day"))
  }
  for id in ["next", "save"] where life.someone.controls.contains(.tap(id)) {
    await life.press(.tap(id))
  }
  await life.follow(3)
}

@MainActor private func home(_ life: Sixty, is isHome: Bool) async {
  life.someone.iPhone.set { $0.isHome = isHome }
  life.someone.say(isHome ? "came home" : "left home")
  await life.someone.host.wake()
  life.look()
}

/// From tests, through the health question, to one that's running.
@MainActor private func startTest(
  _ life: Sixty, answering: [PageInput] = [.tap("none")]
) async {
  life.someone.open(PageID("tests"))
  for input in [.tap("health")] + answering where life.someone.controls.contains(input) {
    await life.press(input)
  }
  // Someone with a condition ticks it and goes on.
  if answering != [.tap("none")], life.someone.pageID.rawValue == "health-check" {
    await life.follow(2)
  }
  life.someone.open(PageID("tests"))
  for _ in 0..<8 {
    let controls = life.someone.controls
    guard
      let input = ["new", "choose", "use", "start", "next", "continue"].map({ PageInput.tap($0) })
        .first(where: controls.contains)
        ?? controls.first(where: {
          if case .choose = $0 { true } else { false }
        })
    else { break }
    await life.press(input)
  }
  life.someone.say("test pages end on \(life.someone.pageID.rawValue)")
  life.someone.open(.tonight)
}

/// After yes or skip: no nap, no "get up", no test, on any page that would offer one.
@MainActor private func offeredNothing(_ life: Sixty) {
  for id in ["tonight", "sleep", "tests", "test-invitation"] {
    life.someone.open(PageID(id))
    for line in life.someone.page?.shown ?? [] {
      let low = line.lowercased()
      if ["take a nap", "a short nap", "get up for a while", "try two changes", "start a new test"]
        .contains(where: low.contains)
      {
        life.fail("after the health answer, \(id) says: \(line)")
      }
    }
  }
  life.someone.open(.tonight)
}

let kinds: [Kind] = [
  Kind(name: "lock-only", prefers: [.tap("lock-only")], sleeps: nil),
  Kind(
    name: "owl", start: DateComponents(year: 2026, month: 10, day: 6, hour: 20), wakes: 11,
    evening: 23),
  Kind(name: "shifts") { life, day in
    if day % 7 == 2 { await newShifts(life) }
  },
  Kind(name: "baby", quietFrom: 5) { life, day in
    if day == 5 { await changed("baby")(life) }
  },
  Kind(
    name: "ramadan", start: DateComponents(year: 2027, month: 2, day: 2, hour: 20), quietFrom: 6
  ) { life, day in
    if day == 3 {
      await changed("ramadan")(life)
      life.someone.open(PageID("ramadan"))
      await life.press(.tap("save"))
      await life.follow(3)
    }
  },
  Kind(name: "student") { life, day in
    if day == 2 {
      life.someone.open(PageID("daytime-lock"))
      await life.press(.type("name", "Study"))
      await life.press(.tap("save-day"))
    }
    if day == 3 {
      life.someone.open(PageID("only-at-home"))
      await life.press(.tap("set-home"))
      await life.follow(2)
    }
    // Whatever was tapped since, it's on again before they go.
    if day == 19 {
      life.someone.open(PageID("only-at-home"))
      await life.press(.tap("set-home"))
      await life.follow(2)
    }
    if day == 20 { await home(life, is: false) }
    if (21...26).contains(day) {
      life.someone.wait(till: 2, 0)
      await life.someone.host.wake()
      let rules = life.someone.host.snapshot().rules
      // Only while the switch is still on: a random tap can have turned it off.
      if life.someone.iPhone.isShut && rules.onlyAtHome {
        life.fail("away from home, and apps shut at 2 am")
      }
      life.someone.say("2 am, only at home \(rules.onlyAtHome), shut \(life.someone.iPhone.isShut)")
    }
    if day == 27 { await home(life, is: true) }
  },
  Kind(name: "flyer") { life, day in
    let zone: String? = day == 10 ? "Europe/Istanbul" : day == 17 ? "America/Toronto" : nil
    guard let zone else { return }
    life.someone.iPhone.set { $0.zone = zone }
    life.someone.say("zone \(zone)")
    await life.someone.front()
    life.look()
    await life.follow(4)
  },
  Kind(name: "health-yes", prefers: [.choose("conditions", "epilepsy")]) { life, day in
    if day == 4 { await startTest(life, answering: [.choose("conditions", "epilepsy")]) }
    if day % 11 == 5 { await life.openPage("cant-sleep", taps: 3) }
    if day > 4 { offeredNothing(life) }
  },
  Kind(name: "health-skip", prefers: [.tap("skip")]) { life, day in
    if day == 4 { await startTest(life, answering: [.tap("skip")]) }
    if day % 11 == 5 { await life.openPage("cant-sleep", taps: 3) }
    if day > 4 { offeredNothing(life) }
  },
  Kind(name: "skips-all", refuses: true, sleeps: nil),
  Kind(name: "no-watch", wakes: 9, evening: 20, sleeps: nil),
  Kind(name: "tester", prefers: [.tap("none")]) { life, day in
    if day == 8 { await startTest(life) }
    if day == 19 { await newShifts(life) }
    if day == 22 { await life.openPage("daytime-lock", taps: 8) }
    if day == 34 { await changed("away")(life) }
    if day == 45 { await changed("baby")(life) }
  },
  Kind(name: "sundays", opens: [1]),
]

/// Some minutes each, so only when asked for, and built for speed:
/// `PEOPLE=1 swift test -c release -Xswiftc -enable-testing --filter PeopleTests`, or with
/// `KIND=owl SEED=7` too. A failure names its kind and seed.
@MainActor @Suite(.serialized) struct PeopleTests {
  @Test(.enabled(if: ProcessInfo.processInfo.environment["PEOPLE"] != nil))
  func sixtyDays() async {
    let environment = ProcessInfo.processInfo.environment
    let first = UInt64(environment["SEED"] ?? "") ?? 1
    let count = UInt64(environment["LIVES"] ?? "") ?? 1
    var times: [String: Int] = [:]
    var shown: [String: String] = [:]
    var sentences: [String] = []
    for kind in kinds where environment["KIND"].map({ $0 == kind.name }) ?? true {
      for seed in first..<(first + count) {
        let life = Sixty(kind, seed: seed)
        await byItsOwnClock { await life.live(days: Int(environment["DAYS"] ?? "") ?? 60) }
        for (what, how) in life.found {
          let key = "\(kind.name): \(what)"
          times[key, default: 0] += 1
          if shown[key] == nil { shown[key] = how }
        }
        sentences += life.said.map { "\(kind.name) \(seed) | \($0.key) | \($0.value)" }
        let clock = ContinuousClock()
        let before = clock.now
        await life.someone.launch()
        print("PERSON \(kind.name) seed \(seed) opened in \(clock.now - before) \(life.size)")
      }
    }
    for (what, how) in shown.sorted(by: { $0.key < $1.key }) {
      print("FAULT [\(times[what] ?? 0)] \(what)\n    \(how)")
    }
    if let path = environment["SENTENCES"] {
      try? sentences.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }
    #expect(shown.isEmpty, "seeds \(first) to \(first + count - 1)")
  }
}
