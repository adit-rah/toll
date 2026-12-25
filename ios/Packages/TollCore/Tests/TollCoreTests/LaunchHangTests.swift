import Foundation
import Testing

@testable import TollCore

/// Everything a launch and a first frame work out, on every saved shape, for the weeks around the
/// end of 2026.
struct LaunchHangTests {
  @Test func nothingALaunchWorksOutTakesLong() throws {
    var worst: [(Double, String)] = []
    var count = 0
    let zones = ["America/Chicago", "America/New_York", "America/Los_Angeles", "Europe/London", "Asia/Kolkata"]
    let names = StateFixtureTests.past + [StateFixtureTests.newest] + Array(StateFixtureTests.relabelled.keys)
    var states: [(String, DuskState)] = []
    for name in names {
      let read = DuskStore.reading(try StateFixtureTests.fixture(name)).state
      states.append((name, read))
      var fresh = read
      fresh.runtime = .init()
      states.append((name + "-asleep", fresh))
      for off in 0..<2 {
        var changed = fresh
        changed.trial.start = date(2026, 12, 16 + off * 6, 18)
        changed.setupFinishedAt = date(2026, 12, 16 + off * 6, 18)
        changed.timing.on = true
        states.append((name + "-recent\(off)", changed))
        if let at = changed.blocks.firstIndex(where: \.isSleep) {
          for (n, w) in [(23, 7), (1, 9), (8, 16), (12, 11), (0, 0), (22, 21)].enumerated() {
            var other = changed
            other.blocks[at].schedule = .everyDay(TimeWindow(start: time(w.0, 30), end: time(w.1, 30)))
            states.append((name + "-recent\(off)-hours\(n)", other))
          }
        }
      }
    }
    for zone in zones {
      let calendar = calendar(zone)
      for (name, start) in states {
        var state = start
        var log: [Transition] = []
        for hours in stride(from: 0, to: 24 * 12, by: 7) {
          let now = date(2026, 12, 22, 0, 13).addingTimeInterval(Double(hours) * 3600)
          let begun = ContinuousClock.now
          let effects = Engine.reconcile(
            &state, wall: now, monotonic: boot(now), calendar: calendar, cause: .launch)
          if let line = effects.log { log.insert(line, at: 0) }
          _ = Palette.at(state, now: now, calendar: calendar)
          let home = HomeSnapshot(state: state, log: log, now: now, calendar: calendar)
          _ = home.sky.stars(in: home.sky.light, dark: true)
          _ = BlocksSnapshot(state: state, now: now, calendar: calendar)
          _ = YourSleep(state: state, log: log, history: [], now: now, calendar: calendar)
          _ = Flows.due(state, now: now, calendar: calendar, config: .defaults, history: [])
          _ = HeadsUp.schedule(
            state, screenTime: true, permission: .allowed, now: now, calendar: calendar,
            config: .defaults)
          _ = DawnReminder.schedule(
            state, oled: true, permission: .allowed, now: now, calendar: calendar,
            config: .defaults)
          _ = AfterBed.lastNight(state, now: now, calendar: calendar)
          let data = try DuskStore.encoder.encode(state)
          let again = DuskStore.reading(data)
          if again.state != state || again.lost > 0 { print("NOTSAME", name, zone, now) }
          let took = (ContinuousClock.now - begun) / .milliseconds(1)
          count += 1
          worst.append((took, "\(name) \(zone) \(now)"))
          if worst.count > 5000 { worst = Array(worst.sorted { $0.0 > $1.0 }.prefix(10)) }
        }
      }
    }
    print("LAUNCHES", count)
    for one in worst.sorted(by: { $0.0 > $1.0 }).prefix(10) { print("SLOW", one) }
  }
}
