import Foundation
import Promises
import Testing

/// The plan over a year and a bit, for the two whose lives keep changing shape.
/// `PEOPLE=1 swift test -c release -Xswiftc -enable-testing --filter YearTests`
@MainActor @Suite(.serialized) struct YearTests {
  private nonisolated static let asked = ProcessInfo.processInfo.environment["PEOPLE"] != nil

  /// Prints a line whenever what the plan and the lock hold changes shape.
  private func watched(
    _ name: String, _ each: @escaping @MainActor (Sixty, Int) async -> Void
  ) -> (Kind, () -> [String]) {
    let seen = Seen()
    let start = DateComponents(
      year: 2027, month: name == "ramadan" ? 2 : 3, day: 2, hour: 20)
    let kind = Kind(name: name, start: start) { life, day in
      await each(life, day)
      let now = life.someone.host.snapshot()
      let shape =
        "situation \(now.situation.rawValue) lines \(life.someone.kept.lines) "
        + "daytime \(now.daytime.map { "\($0.name) \($0.from.minutes)-\($0.to.minutes)" }.sorted()) "
        + "usual "
        + (now.usual?.byWeekday.sorted { $0.key < $1.key }
          .map { "\($0.key):\($0.value.lock.minutes)-\($0.value.unlock.minutes)" }
          .joined(separator: " ") ?? "none")
      if shape != seen.last {
        seen.last = shape
        seen.lines.append("day \(day) \(life.someone.clock): \(shape)")
      }
    }
    return (kind, { seen.lines })
  }

  private func walk(_ kind: Kind, _ lines: () -> [String]) async {
    let life = Sixty(kind, seed: 1)
    let days = Int(ProcessInfo.processInfo.environment["DAYS"] ?? "") ?? 400
    await byItsOwnClock { await life.live(days: days) }
    print("YEAR \(kind.name) \(life.size)")
    for line in lines() { print("YEAR \(kind.name) \(line.prefix(900))") }
    for (what, how) in life.found.sorted(by: { $0.key < $1.key }) {
      print("FAULT \(what)\n    \(how)")
    }
    #expect(life.found.isEmpty)
  }

  @Test(.enabled(if: asked)) func aYearOfShifts() async {
    let (kind, lines) = watched("shifts") { life, day in
      if day % 7 == 2 { await newShifts(life) }
    }
    await walk(kind, lines)
  }

  @Test(.enabled(if: asked)) func aYearFromOneRamadanToTheNext() async {
    let (kind, lines) = watched("ramadan") { life, day in
      // The next year's, a little before it.
      if day == 3 || day == 345 {
        await changed("ramadan")(life)
        life.someone.open(PageID("ramadan"))
        await life.press(.tap("save"))
        await life.follow(3)
      }
    }
    await walk(kind, lines)
  }
}

@MainActor private final class Seen {
  var last = ""
  var lines: [String] = []
}
