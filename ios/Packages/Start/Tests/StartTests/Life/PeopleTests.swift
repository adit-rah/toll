import Foundation
import Promises
import Testing

private func changed(_ what: String) -> @MainActor (Sixty) async -> Void {
  { life in
    life.someone.open(PageID("something-changed"))
    await life.press(.choose("changed", what))
    await life.follow(10)
  }
}

let kinds: [Kind] = [
  Kind(name: "lock-only", prefers: [.tap("without-locking")]),
  Kind(name: "owl", wakes: 11, evening: 23),
  Kind(name: "shifts") { life, day in
    guard day % 7 == 2 else { return }
    await changed("shifts")(life)
    life.someone.open(PageID("shifts"))
    let days = life.someone.controls.filter { $0 != .tap("ask") }
    if let pick = days.randomElement() {
      await life.press(pick)
      await life.follow(5)
    }
  },
  Kind(name: "baby") { life, day in
    if day == 5 { await changed("baby")(life) }
  },
  Kind(name: "ramadan", start: DateComponents(year: 2027, month: 2, day: 2, hour: 20)) {
    life, day in
    if day == 3 {
      await changed("ramadan")(life)
      life.someone.open(PageID("ramadan"))
      await life.press(.tap("save"))
      await life.follow(3)
    }
  },
  Kind(name: "student") { life, day in
    if day == 2 || day == 20 {
      await life.openPage("daytime-lock", taps: 10)
    }
    if day == 3 {
      life.someone.open(PageID("only-at-home"))
      await life.press(.tap("set-home"))
      await life.follow(3)
    }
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
    if day % 9 == 4 { await life.openPage("tests") }
    if day % 11 == 5 { await life.openPage("cant-sleep", taps: 3) }
  },
  Kind(name: "skips-all", refuses: true),
  Kind(name: "no-watch", wakes: 9, evening: 20),
  Kind(name: "tester", prefers: [.tap("none")]) { life, day in
    if day == 16 || day == 30 { await life.openPage("tests", taps: 8) }
    if day == 19 { await changed("shifts")(life) }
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
        await life.live(days: Int(environment["DAYS"] ?? "") ?? 60)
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
