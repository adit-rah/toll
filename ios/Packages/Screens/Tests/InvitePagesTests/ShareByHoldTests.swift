import Foundation
import Promises
import StandIns
import Testing

@testable import InvitePages

/// Touching and holding your window is the way to share it, once a picture of it can be made.
struct ShareByHoldTests {
  private func now(canShare: Bool) -> Snapshot {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    now.friendsNow = FriendsNow(place: .here)
    if canShare { now.own[.sharesWindows] = true }
    return now
  }

  private func hold(_ now: Snapshot) -> PageButton? {
    Invite.page(.yourWindow, Invite.State(), now).parts.lazy.compactMap { part -> PageButton? in
      if case .framed(_, let hold) = part { hold } else { nil }
    }.first
  }

  @Test func holdingItOpensSharing() {
    var state = Invite.State()
    let button = hold(now(canShare: true))
    #expect(button?.label.text == "Share your window")
    let steps = Invite.tap(
      .tap(button?.id ?? ""), on: .yourWindow, &state, now(canShare: true))
    #expect(steps == [.go(.shareWindow)])
  }

  @Test func withNoPictureToMakeThereIsNothingToHold() {
    #expect(hold(now(canShare: false)) == nil)
  }
}
