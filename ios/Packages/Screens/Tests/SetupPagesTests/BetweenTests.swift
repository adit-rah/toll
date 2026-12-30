import Foundation
import Promises
import Testing

@testable import SetupPages

/// The page as it's drawn after a finger has touched it and before anything is saved.
struct BetweenTests {
  @Test func aSwitchTurnsWhereItStands() async {
    let phone = await Phone()
    phone.sleeps(.init(23, 40), .init(7))
    phone.page = .keepsUp
    await phone.choose("keeps", "losesTrack")
    await phone.choose("keeps", "onlyFreeTime")
    await phone.tap("answered")
    await phone.tap("use-found")
    await phone.chooseApps()
    for line in phone.rows.map(\.id) {
      for on in [false, true] {
        let before = phone.rows
        let steps = Setup.tap(.toggle(line, on), on: phone.page, &phone.state, phone.snapshot)
        let between = phone.rows
        await phone.carryOut(steps)
        let after = phone.rows
        func show(_ rows: [Row]) -> String {
          rows.map { "\($0.id)[\($0.time?.text ?? "-") \($0.end == .toggle(true) ? "on" : "off")]" }
            .joined(separator: " ")
        }
        print("\n\(line) -> \(on)\n  before  \(show(before))\n  between \(show(between))\n  after   \(show(after))")
        #expect(between == after)
      }
    }
  }
}
