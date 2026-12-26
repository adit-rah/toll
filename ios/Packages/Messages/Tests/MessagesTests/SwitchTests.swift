import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

/// A switch in Settings: kept, obeyed, and what was already waiting is taken back.
struct SwitchTests {
  private let friend = StandInFriends.some(1)[0]

  @Test func theAppsCommandIsKeptAndTold() async {
    let messenger = messenger()
    let now = rich(.init(18)).now
    #expect(messenger.switchedOff() == [])
    await messenger.heard(.turn(message: "cards", on: false), at: now)
    #expect(messenger.switchedOff() == ["cards"])
    #expect(messenger.card(for: rich(.init(9))) == nil)
    await messenger.heard(.turn(message: "cards", on: true), at: now)
    #expect(messenger.switchedOff() == [])
  }

  @Test(arguments: ["onlyiPhone", "nonsense", "go-to-bed"])
  func whatHasNoSwitchChangesNothing(id: String) async {
    let messenger = messenger()
    await messenger.heard(.turn(message: id, on: false), at: rich(.init(18)).now)
    #expect(messenger.history == History())
  }

  @Test(arguments: ["friendGoToBed", "friendNotes"])
  func aFriendsNoteThatsWaitingIsTakenBack(id: String) async throws {
    let messenger = messenger()
    let centre = FakeCentre()
    let postbox = Postbox(messenger, centre: centre)
    let evening = rich(.init(19))
    let planned = try #require(
      messenger.notification(for: .goToBed(friend, mayLock: true), evening))
    #expect(await postbox.send(planned) == .planned)
    await postbox.replan(evening)
    #expect(await centre.pending().contains { $0.contains("go-to-bed") })

    await messenger.heard(.turn(message: id, on: false), at: evening.now)
    await postbox.replan(evening)
    #expect(await !centre.pending().contains { $0.contains("go-to-bed") })
    // And one planned before the switch isn't added after it.
    #expect(await postbox.send(planned) == .notAllowed)
  }
}
