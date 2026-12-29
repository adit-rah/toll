import Foundation
import Promises
import Testing

@testable import Friends

/// A written note whose tap didn't get out. It goes with a later tap that sends at once, or not at all.
@Suite struct MissedTapTests {
  /// A goodnight at 11:40 pm with no way out.
  private static func missed() async throws -> Pair {
    let two = try await Pair()
    two.clock.now = at(10, 23, 40)
    await two.office.goDown()
    await two.ada.write(.goodnight)
    await two.office.goDown(false)
    return two
  }

  private static func got(_ two: Pair) throws -> [Note] {
    guard case .circle(let circle) = two.sam.store.read() else { return [] }
    return circle.people.flatMap(\.notes).map(\.note)
  }

  private static func unsent(_ two: Pair) -> Bool { !two.ada.now.unsent.isEmpty }

  @Test(arguments: [false, true])
  func theNextTapTakesItOnce(isKilled: Bool) async throws {
    let two = try await Self.missed()
    if isKilled { two.ada.restart() }
    two.clock.now = at(10, 23, 50)
    await two.both()
    #expect(try Self.got(two) == [])
    two.clock.now = at(10, 23, 55)
    await two.ada.write(.bigDay)
    for _ in 0..<3 { await two.both() }
    #expect(try Self.got(two).filter { $0 == .goodnight }.count == 1)
    #expect(!Self.unsent(two))
  }

  @Test(arguments: [1, 2])
  func oneWhoseEveningIsOverNeverGoesAndIsSaid(days: Int) async throws {
    let two = try await Self.missed()
    two.ada.restart()
    two.clock.now = at(10 + days, 9)
    await two.both()
    #expect(Self.unsent(two))
    await two.ada.write(.bigDay)
    two.toSlot()
    await two.both()
    #expect(try !Self.got(two).contains(.goodnight))
  }
}
