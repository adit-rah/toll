import Foundation
import Testing

@MainActor @Suite struct ExploreTests {
  /// Only run by hand: `WALK=begin,type,use swift test --filter ExploreTests` prints each page.
  @Test func walk() async {
    guard ProcessInfo.processInfo.environment["WALK"] != nil else { return }
    let someone = Someone()
    await someone.launch()
    let script = ProcessInfo.processInfo.environment["WALK"] ?? ""
    print(someone.describe())
    for word in script.split(separator: ",").map(String.init) {
      let part = word.split(separator: ":").map(String.init)
      switch part[0] {
      case "till": someone.wait(till: Int(part[1]) ?? 0, part.count > 2 ? Int(part[2]) ?? 0 : 0)
      case "min": someone.wait(minutes: Int(part[1]) ?? 0)
      case "kill": await someone.launch()
      case "full": someone.iPhone.set { $0.isFull = true }
      case "room": someone.iPhone.set { $0.isFull = false }
      case "noaccess": someone.iPhone.takeAwayScreenTime()
      case "access": someone.iPhone.set { $0.allows = true }
      case "front": await someone.front()
      case "tab": someone.show(.init(rawValue: part[1]) ?? .tonight)
      case "leave": someone.leave()
      case "on": await someone.act(.toggle(part[1], true))
      case "off": await someone.act(.toggle(part[1], false))
      case "pick": await someone.act(.choose(part[1], part[2]))
      default: await someone.tap(word)
      }
      print("--- \(word)\n" + someone.describe())
    }
    print("NOTIFICATIONS \(someone.iPhone.state.withLock { $0.notifications })")
  }
}
