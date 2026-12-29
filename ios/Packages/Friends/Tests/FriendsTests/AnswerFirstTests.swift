import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// Every answer is held. A note tapped before it's given out must not be lost.
struct AnswerFirstTests {
  /// Ada's link, accepted by Sam at 1 am.
  private func acceptedAtNight() async throws -> Pair {
    let two = try await Pair(hung: false)
    await two.sam.tap(.setLook(sea))
    await two.sam.tap(.begin)
    guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return two
    }
    two.clock.now = at(11, 1)
    #expect(await two.sam.tap(.acceptInvitation(link, named: "Ada", sea)))
    return two
  }

  /// The note gets there first, and waits at the server until the answer is in.
  @Test(arguments: [13, 14])
  func aNoteAheadOfTheAnswerWaitsForIt(at hour: Int) async throws {
    let two = try await acceptedAtNight()
    two.clock.now = at(11, hour)
    await two.sam.write()
    two.clock.now = at(11, 21, 5)
    for _ in 0..<2 { await two.ada.look() }
    #expect(two.ada.now.friends.count == 1 && two.ada.now.invited.isEmpty)
    #expect(two.ada.now.notes.values.first == .goodnight)
  }

  @Test func aNoteThatCouldNotGoNeverOvertakesTheAnswer() async throws {
    let two = try await Pair(hung: false)
    await two.sam.tap(.setLook(sea))
    await two.sam.tap(.begin)
    guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    await two.office.goDown()
    #expect(await two.sam.tap(.acceptInvitation(link, named: "Ada", sea)))
    await two.sam.write()
    await two.office.goDown(false)
    await two.both()
    #expect(two.ada.now.friends.isEmpty)
    await two.sam.write(.talkTomorrow)
    two.clock.now += 16 * 60
    for _ in 0..<2 { await two.ada.look() }
    #expect(two.ada.now.friends.count == 1 && !two.ada.now.notes.isEmpty)
  }

  @Test func aNoteFromSomeoneWhoNeverAnsweredIsNothing() async throws {
    let two = try await Pair(hung: false)
    guard case .link(let link) = await two.ada.desk.invite("Sam", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    let invitation = try #require(two.ada.letters.invitation(from: link))
    let clock = two.clock
    let changed = StandInLetters(two.office, now: { clock.now })
    _ = try await changed.openBox(deliverTo: nil, after: .startFresh)
    _ = try await changed.send(
      .said(.goodnight, night: Night(containing: clock.now, in: StandInPost.utc)),
      to: invitation.box, pass: invitation.pass, notAfter: clock.now + 86400)
    await two.ada.look()
    #expect(two.ada.now.friends.isEmpty && two.ada.now.notes.isEmpty)
  }
}
