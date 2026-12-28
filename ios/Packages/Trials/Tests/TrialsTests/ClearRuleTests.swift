import Testing

@testable import Trials

@Suite struct ClearRuleTests {
  /// Five made-up people whose nights follow from their number and the day.
  private func person(_ p: Int) -> [ClearRule.Sample] {
    let effect = [0, 45, -40, 20, 10][p]
    return (0..<90).compactMap { i in
      guard (i * 7 + p) % 11 != 0 else { return nil }
      let on = (i + p) % 4 < 2
      let weekend = (i + p) % 7 >= 5
      var at = 690 + (i * i * 31 + i * (17 + p) + p * 97) % 101 - 50
      at += (weekend ? 45 : 0) - (on ? effect : 0) + (i % 23 == 5 ? 400 : 0)
      return ClearRule.Sample(day: i, on: on, weekend: weekend, asleep: Double(at))
    }
  }

  @Test func theSameDifferenceAndErrorAsTheStudy() throws {
    let expected: [[(days: Int, minutes: Double, error: Double)]] = [
      [(20, -13.3305, 9.665), (50, -10.3639, 11.1037), (90, -7.6888, 8.9272)],
      [(20, 56.9498, 16.2744), (50, 49.981, 12.6188), (90, 42.9729, 8.503)],
      [(20, -33.5327, 24.4314), (50, -42.2554, 9.7902), (90, -43.0248, 7.8158)],
      [(20, -3.5396, 20.7437), (50, 21.5994, 10.7058), (90, 14.0123, 8.6574)],
      [(20, -15.1035, 19.3393), (50, -14.841, 12.9281), (90, 8.6107, 9.7929)],
    ]
    for (p, rows) in expected.enumerated() {
      for row in rows {
        let found = try #require(ClearRule.difference(person(p), days: row.days))
        #expect(abs(found.minutes - row.minutes) < 0.01, "person \(p), day \(row.days)")
        #expect(abs(found.error - row.error) < 0.01, "person \(p), day \(row.days)")
      }
    }
  }

  @Test func theSameAnswerOnTheSameDay() {
    let expected: [(Verdict.Kind, Int)?] = [
      nil, (.helped, 20), (.later, 40), (.helped, 70), nil,
    ]
    for (p, one) in expected.enumerated() {
      let first = stride(from: 20, through: 90, by: 10).lazy
        .compactMap { days in
          let on = (0..<days).count { ($0 + p) % 4 < 2 }
          return ClearRule.look(person(p), days: days, on: on)
        }.first
      #expect(first?.kind == one?.0, "person \(p)")
      #expect(first?.days == one?.1, "person \(p)")
    }
  }

  @Test func tooFewNightsSayNothing() {
    let few = person(1).filter { $0.day % 4 == 0 }
    #expect(ClearRule.look(few, days: 20, on: 10) == nil)
  }
}
