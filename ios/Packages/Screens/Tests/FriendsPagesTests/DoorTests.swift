import Foundation
import Promises
import StandIns
import Testing

@testable import FriendsPages

/// The tab when there's nobody to show, or Friends isn't ready on this iPhone.
@Suite struct DoorTests {
  private func alone(_ place: FriendsNow.Place, _ edit: (inout FriendsNow) -> Void = { _ in })
    -> Snapshot
  {
    var now = at(18, 20)
    now.friendsNow = FriendsNow(place: place)
    edit(&now.friendsNow)
    return now
  }

  @Test func beforeTheFirstFriendItAsksThemToInviteOne() {
    #expect(draw(.friends, alone(.off)).buttons == ["Invite a friend"])
    #expect(draw(.friends, alone(.off)).said.contains("Change your window"))
    let steps = tap(.tap("invite"), on: .friends, alone(.off))
    #expect(steps.contains(.go(.invite)) && steps.last == .send(.friends(.begin)))
  }

  /// The only place a link can be sent again or put away.
  @Test func aLinkThatWasSentIsThereBeforeTheFirstFriend() {
    let now = alone(.here) {
      $0.invited = [.init(id: "1", name: "Noor", link: nil, hasEnded: true)]
    }
    let page = draw(.friends, now)
    #expect(page.main?.label.plain == "Invite a friend")
    #expect(page.said.contains("Noor") && page.said.contains("This link has ended"))
    #expect(tap(.tap("link-1"), on: .friends, now) == [.send(.friends(.endInvitation("1")))])
  }

  @Test func withoutTheInternetItSaysSoAndKeepsTheWindows() {
    let page = draw(.friends, at(18, 20) { $0.isOffline = true })
    #expect(page.lead?.plain.hasPrefix("No internet.") == true)
    #expect(page.corner?.label.plain == "Invite" && page.said.contains("Sam"))
  }

  /// Nobody is asked about where there's nobody: their list is on the other iPhone.
  @Test func anotherPhonesFriendsAreNotAskedAbout() {
    let someone = FriendsNow.Invited(id: "2", name: "Noor", link: nil, hasEnded: true)
    let elsewhere = alone(.elsewhere) { $0.wantsBack = [someone] }
    #expect(draw(.friends, elsewhere).title?.plain == "Use Friends on this iPhone?")
    #expect(tap(.tap("here"), on: .friends, elsewhere) == [.send(.friends(.useHere))])
    let here = alone(.here) { $0.wantsBack = [someone] }
    #expect(draw(.friends, here).title?.plain == "Hang this window?")
  }

  /// Someone new has nothing for iCloud to bring, so their window waits for one tap.
  @Test func windowsThatAreUpWhileItLooksOfferToStartFresh() {
    let now = at(18, 20) { $0.place = .looking }
    let page = draw(.friends, now)
    #expect(page.buttons.contains("Start fresh") && page.said.contains("Sam"))
    #expect(tap(.tap("fresh"), on: .friends, now) == [.send(.friends(.startFresh))])
    #expect(tap(.tap("retry"), on: .friends, now) == [.send(.friends(.begin))])
  }

  /// The tab under it is as it always is, so its cross leads somewhere.
  @Test func aWindowThatJustWentUpOpensOverTheTab() {
    let now = at(18, 20) { $0.justHung = [id(0)] }
    let tab = draw(.friends, now)
    #expect(tab.over == .hung && tab.tab == .friends && tab.said.contains("Sam"))
    #expect(draw(.friends, at(18, 20)).over == nil)
    let waiting = at(18, 20) {
      $0.justHung = [id(0)]
      $0.place = .looking
    }
    #expect(draw(.friends, waiting).over == .hung)
    var night = now
    night.lock = LockStatus(
      locked(from: now.now), span: nil, apps: 6, unlocksLeft: 3, version: 1)
    #expect(draw(.friends, night).over == nil)
  }

  @Test func atNightThereIsNothingToStart() {
    var now = alone(.off)
    now.lock = LockStatus(
      locked(from: now.now), span: nil, apps: 6, unlocksLeft: 3, version: 1)
    #expect(draw(.friends, now).buttons.isEmpty)
    #expect(tap(.tap("invite"), on: .friends, now) == [])
  }
}
