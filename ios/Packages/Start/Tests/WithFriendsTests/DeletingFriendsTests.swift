import Foundation
import Promises
import Testing

@testable import Start
@testable import StartDevice

/// "Delete everything" with friends, over the app's own host.
@Suite(.timeLimit(.minutes(1))) @MainActor struct DeletingFriendsTests {
  @Test func everythingOfFriendsGoesAndTheBoxIsClosed() async throws {
    let two = try await TwoFriends()
    await two.ada.deleteEverything()
    #expect(two.ada.now.deletion == .done)
    #expect(two.office.boxes == 1)
    #expect(two.ada.phone.items == [])
    #expect(!two.ada.phone.files.contains { $0.contains("friends") })
    #expect(two.ada.friends.friends.isEmpty && two.ada.friends.place == .off)
  }

  /// A look at the server was under way. Its answer comes after everything is gone.
  @Test func aLateAnswerBringsNothingBack() async throws {
    let two = try await TwoFriends()
    let (sam, ada) = (try two.samAtAdas, try two.adaAtSams)
    #expect(await two.sam.send(.send(.bigDay, to: ada)))
    two.office.hold(["/collect", "/leave"])
    let old = try #require(two.ada.host.started.friends?.friends)
    let now = two.clock.now
    let look = Task { await old.lookAgain(at: now) }
    let note = Task { await old.send(.send(.goodMorning, to: sam), at: now) }
    for _ in 0..<400 where !two.office.isHoldingSomeone {
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(two.office.isHoldingSomeone)

    await two.ada.deleteEverything()
    #expect(two.ada.now.deletion == .done)
    two.office.letThrough()
    await look.value
    _ = await note.value
    #expect(two.ada.phone.items == [])
    #expect(!two.ada.phone.files.contains { $0.contains("friends") })

    // And whoever starts again starts with nobody.
    #expect(await two.ada.send(.startFresh))
    #expect(two.ada.friends.place == .here && two.ada.friends.friends.isEmpty)
  }

  /// The page comes back in time, says it's still going, and the next opening closes the box.
  @Test(arguments: [true, false])
  func aServerThatDoesntAnswerHoldsNothingUp(isSilent: Bool) async throws {
    let two = try await TwoFriends()
    if isSilent { two.office.hold(["/close"]) } else { two.office.connect(false) }
    let began = ContinuousClock.now
    await two.ada.deleteEverything()
    #expect(ContinuousClock.now - began < .seconds(8))
    #expect(two.ada.now.deletion == .stillGoing)
    #expect(!two.ada.phone.files.contains { $0.contains("friends") })
    #expect(two.ada.friends.friends.isEmpty)
    #expect(two.ada.host.started.lock != nil && two.ada.host.started.plan != nil)

    two.office.letThrough()
    two.office.connect(true)
    await two.ada.open()
    #expect(two.ada.now.deletion == .done)
    #expect(two.office.boxes == 1)
    #expect(two.ada.phone.items == [])
  }

  /// Setting friends up again while the old box is still to be closed closes it first.
  @Test func startingAgainBeforeTheOldBoxIsClosedLeavesOneBox() async throws {
    let two = try await TwoFriends()
    two.office.connect(false)
    await two.ada.deleteEverything()
    two.office.connect(true)
    #expect(await two.ada.send(.startFresh))
    #expect(two.ada.friends.place == .here)
    for _ in 0..<3 { await two.ada.open() }
    #expect(two.ada.friends.place == .here)
    #expect(two.office.boxes == 2)
  }
}
