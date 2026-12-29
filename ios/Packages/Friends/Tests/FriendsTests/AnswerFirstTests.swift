import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// An answer handed in at night is given out at noon. A note tapped before then must not be lost.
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

  /// At 9 the note is ahead of the held copy. At 2 pm it's behind it.
  @Test(arguments: [9, 14])
  func aNoteByDayArrivesWithTheAnswer(at hour: Int) async throws {
    let two = try await acceptedAtNight()
    two.clock.now = at(11, hour)
    await two.sam.write()
    two.clock.now = at(11, hour, 5)
    await two.ada.look()
    #expect(two.ada.now.friends.count == 1 && two.ada.now.invited.isEmpty)
    #expect(two.ada.now.notes.values.first == .goodnight)
    // The answer twice over changes nothing.
    two.clock.now = at(11, 18, 1)
    await two.ada.look()
    #expect(two.ada.now.friends.count == 1 && two.ada.now.invited.isEmpty)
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
    await two.ada.look()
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
