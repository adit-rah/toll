import Foundation
import Testing

@MainActor @Suite struct YearTests {
  @Test func aYearOfNightsStillOpens() async {
    guard ProcessInfo.processInfo.environment["YEAR"] != nil else { return }
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    for day in 0..<365 {
      someone.wait(till: 23, 30)
      someone.wait(till: 8, 0)
      if day % 7 == 0 { await someone.launch() }
    }
    let began = ContinuousClock.now
    await someone.launch()
    _ = someone.describe()
    print(
      "YEAR open \(ContinuousClock.now - began), nights \(someone.host.snapshot().nights.count)")
    someone.show(.sleep)
    print(someone.describe())
  }
}
