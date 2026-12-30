import Foundation
import Pages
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

  @Test func whenNeitherCanBeMadeThePageSaysSo() {
    var state = Invite.State()
    let failed = PageStep.share(.window(WindowID(rawValue: "lake"), film: true))
    _ = Invite.tap(.failed(failed), on: .shareWindow, &state, now(canShare: true))
    let parts = Invite.page(.shareWindow, state, now(canShare: true)).parts
    #expect(parts.contains(.note(Phrase("This iPhone is full, so nothing was saved."))))
  }

  @Test func afterTheLockNothingOffersToShare() {
    var night = now(canShare: true)
    night.lock = Snapshot.standIn(People.losesTrack, at: TimeOfDay(23, 50)).lock
    #expect(night.lock.isNight)
    #expect(hold(night) == nil)
    #expect(Invite.page(.shareWindow, Invite.State(), night).main == nil)
  }
}

/// "Your window" can be any view they have, not only the free ones.
struct OwnViewsTests {
  private struct Held: Codable, Sendable, Equatable { let window: WindowID }

  @Test func everyViewTheyHaveIsOffered() {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    now.friendsNow = FriendsNow(place: .here)
    now.facts[FactKey<[Held]>("windows.own")] = Fact(
      [Held(window: WindowID(rawValue: "lake"))], source: .told, asOf: now.now)
    let offered = Invite.page(.yourWindow, Invite.State(), now).parts.flatMap { part in
      if case .windows(_, let views, _, _) = part { views.map(\.id.rawValue) } else { [String]() }
    }
    #expect(offered.contains("lake"))
    #expect(offered.count == Set(offered).count)
  }
}
