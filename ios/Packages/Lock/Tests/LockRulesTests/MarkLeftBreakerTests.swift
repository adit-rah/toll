import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// A look's mark is gone when nobody is looking any more, in every order of three programs that all come to their
/// end.
struct MarkLeftBreakerTests {
  typealias Two = TwoAtOnceBreakerTests
  typealias Three = ThreeAtOnceBreakerTests

  static func life(_ seed: UInt64) throws -> String? {
    var dice = Dice(seed: seed)
    let moment = Two.Moment.allCases.randomElement(using: &dice) ?? .night
    let base = try Two.lived(moment)
    base.phone.ticks = Ticks(boot: "0", seconds: 1e6)
    base.ask(nil)
    let lived = Lived(copying: base)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    phone.now = lived.now
    let commands: [LockCommand?] = [
      nil, nil, nil, .unlock(.urgent), .unlock(.fiveMinutes), .unlockForHelp, .lockAgain, .imUp,
      .skipTonight, .lockNow(from: .app), .setUsual(Two.hours),
    ]
    var story = ["\(moment)"]
    var lanes: [Lane] = []
    for index in 0..<3 {
      let command = commands.randomElement(using: &dice) ?? nil
      story.append("\(index): \(command.map { "\($0)" } ?? "look")")
      lanes.append(
        Three.start(.init(index == 0 ? .app : .tap, command), on: phone, isApp: index == 0))
      lanes[index].goOn(Int.random(in: 0..<45, using: &dice))
    }
    while !lanes.isEmpty {
      lanes[Int.random(in: 0..<lanes.count, using: &dice)]
        .goOn([1, 2, 3, 5, 9, 20].randomElement(using: &dice) ?? 1)
      lanes.removeAll { $0.isOver }
    }
    guard let left = phone.files[LockFiles.looking] else { return nil }
    return "\(seed) \(story.joined(separator: ", ")): \(String(decoding: left, as: UTF8.self))"
  }

  @Test func noMarkIsLeft() throws {
    let left = try (0..<UInt64(120)).compactMap(Self.life)
    #expect(left.isEmpty, "\(left.count): \(left.prefix(3).joined(separator: "\n"))")
  }
}
