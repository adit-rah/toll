import Foundation
import FriendsPages
import Pages
import Promises
import StartKeepers
import Testing

@testable import InvitePages
@testable import Start

/// The ways into Friends from outside its pages: a link, "Yes" on a notification, and a lock.
@Suite(.timeLimit(.minutes(1))) @MainActor struct DoorsInTests {
  private func link(from two: TwoFriends) async throws -> (URL, Someone) {
    let third = Someone(two.office, two.clock)
    await third.open()
    #expect(await third.send(.startFresh))
    #expect(await two.ada.send(.invite("Leo")))
    guard case .link(let link) = two.ada.friends.newLink else { throw Missing() }
    return (link, third)
  }
  private struct Missing: Error {}

  private func tap(_ link: URL, _ someone: Someone) async -> PageID? {
    someone.host.heard(link: link)
    await someone.host.openInvitation()
    defer { someone.host.toOpen = nil }
    return someone.host.toOpen
  }

  private func page(_ someone: Someone) -> Page {
    Invite.page(.joining, Invite.State(), someone.now)
  }

  private func hang(_ someone: Someone) async {
    var state = Invite.State()
    for step in Invite.tap(.tap("hang"), on: .joining, &state, someone.now) {
      _ = await someone.host.carryOut(step)
    }
  }

  @Test func aLinkTappedOpensItsPageAndHangsOnce() async throws {
    let two = try await TwoFriends()
    let (url, leo) = try await link(from: two)
    #expect(await tap(url, leo) == .joining)
    #expect(page(leo).main?.id == "hang")
    await hang(leo)
    await leo.open { !$0.friends.isEmpty }
    #expect(await tap(url, leo) == .joining)
    guard case .alreadyFriends = leo.friends.joining else {
      Issue.record("\(String(describing: leo.friends.joining))")
      return
    }
  }

  @Test func theSenderTappingTheirOwnLinkIsToldSo() async throws {
    let two = try await TwoFriends()
    let (url, _) = try await link(from: two)
    #expect(await tap(url, two.ada) == .joining)
    #expect(two.ada.friends.joining == .ownLink)
  }

  /// Before setup, and before the box is made: the window goes up all the same.
  @Test func aLinkOnAPhoneThatNeverUsedFriendsHangsAWindow() async throws {
    let two = try await TwoFriends()
    let (url, _) = try await link(from: two)
    let new = Someone(two.office, two.clock)
    new.host.heard(link: url)
    await new.open()
    await new.host.openInvitation()
    #expect(new.host.toOpen == .joining)
    await hang(new)
    #expect(new.friends.friends.map(\.name) == ["Friend"])
    // iCloud's list may take a minute. The page offers not to wait for it.
    #expect(await new.send(.startFresh))
    await new.open { !$0.friends.isEmpty }
  }

  @Test func aLinkWithFriendsTurnedOffStillHangs() async throws {
    let two = try await TwoFriends()
    let (url, leo) = try await link(from: two)
    #expect(await leo.send(.turnOff))
    #expect(await tap(url, leo) == .joining)
    #expect(page(leo).main?.id == "hang")
    await hang(leo)
    #expect(await leo.send(.startFresh))
    await leo.open { !$0.friends.isEmpty }
  }

  /// The one who sent it drops an answer that comes after 7 days, and can't say so to anyone.
  @Test func aLinkPastItsSevenDaysHangsNothingAtTheSender() async throws {
    let two = try await TwoFriends()
    let (url, leo) = try await link(from: two)
    two.clock.turn(to: 19, 12)
    #expect(await tap(url, leo) == .joining)
    await hang(leo)
    for _ in 0..<5 { await two.ada.open() }
    #expect(two.ada.friends.friends.count == 1)
  }

  @Test func whileAppsAreLockedALinkOnlySaysItCanWait() async throws {
    let two = try await TwoFriends()
    let (url, leo) = try await link(from: two)
    two.clock.turn(to: 10, 23, 30)
    #expect(await tap(url, leo) == .joining)
    #expect(leo.now.lock.isNight)
    #expect(page(leo).main == nil && page(leo).parts.isEmpty)
  }

  @Test func theSecondOfTwoLinksIsTheOneOpened() async throws {
    let two = try await TwoFriends()
    let (first, leo) = try await link(from: two)
    #expect(await two.ada.send(.doneWithLink))
    #expect(await two.ada.send(.invite("Kim")))
    guard case .link(let second) = two.ada.friends.newLink else { throw Missing() }
    leo.host.heard(link: first)
    leo.host.heard(link: second)
    await leo.host.openInvitation()
    guard case .window(let opened, _) = leo.friends.joining else { throw Missing() }
    #expect(opened == second)
  }

  @Test func withNoPostOfficeALinkOpensNothing() async throws {
    let ada = Someone(nil, Clock(10, 19))
    await ada.open()
    let url = try #require(URL(string: "https://example.invalid/w/rooftops/panes/white#x"))
    #expect(await tap(url, ada) == nil)
  }

  private var doors: FriendDoorsKeeper {
    FriendDoorsKeeper(PartContext(kept: nil))
  }

  private func asked() async throws -> (TwoFriends, Someone, UUID, Date) {
    let two = try await TwoFriends()
    two.clock.turn(to: 10, 19)
    await two.ada.open()
    let at = Clock.at(10, 22, 30)
    #expect(await two.ada.send(.askToTurnIn(at: at, with: try two.samAtAdas)))
    await two.sam.open { $0.turnIns.first?.stage == .theyAsk }
    let sam = Someone(on: two.sam.phone, two.clock, keepers: [doors])
    await sam.open { $0.turnIns.first?.stage == .theyAsk }
    return (two, sam, try two.adaAtSams, at)
  }

  private func yes(_ friend: UUID) -> AppCommand {
    .friends(.answerTurnIn(with: friend, yes: true))
  }

  @Test func yesOnTheNotificationLocksThisPhoneToo() async throws {
    let (two, sam, ada, at) = try await asked()
    await sam.host.carryOut(fromOutside: yes(ada))
    #expect(sam.host.toOpen == nil)
    #expect(sam.now.lock.span?.lock == at)
    await two.ada.open { $0.turnIns.first?.stage == .agreed }
  }

  @Test func yesADayLateLocksNothingAndSaysWhy() async throws {
    let (two, sam, ada, _) = try await asked()
    two.clock.turn(to: 11, 22)
    await sam.open()
    let before = sam.now.lock.span?.lock
    await sam.host.carryOut(fromOutside: yes(ada))
    #expect(sam.host.toOpen == .turnInAsk)
    #expect(sam.now.lock.span?.lock == before)
    await two.ada.open()
    #expect(two.ada.friends.turnIns.first?.stage != .agreed)
  }

  @Test func yesToSomeoneSinceRemovedDoesNothing() async throws {
    let (two, sam, ada, _) = try await asked()
    #expect(await sam.send(.takeDown(ada)))
    let before = sam.now.lock.span?.lock
    await sam.host.carryOut(fromOutside: yes(ada))
    #expect(sam.now.lock.span?.lock == before)
    #expect(sam.friends.friends.isEmpty)
    await two.ada.open()
    #expect(two.ada.friends.turnIns.first?.stage != .agreed)
  }

  @Test func theGoodnightForTwoOpensAsTheAgreedLockComes() async throws {
    let (two, sam, ada, _) = try await asked()
    await sam.host.carryOut(fromOutside: yes(ada))
    two.clock.turn(to: 10, 22, 29)
    await sam.open()
    sam.host.openAfterLock()
    #expect(sam.host.toOpen == nil)
    two.clock.turn(to: 10, 22, 30)
    sam.host.openAfterLock()
    #expect(sam.host.toOpen == .turnedIn)
    sam.host.toOpen = nil
    sam.host.openAfterLock()
    #expect(sam.host.toOpen == nil)
  }

  @Test func aLockThatCameWhileTheAppWasAwayOpensNothing() async throws {
    let (two, sam, ada, _) = try await asked()
    await sam.host.carryOut(fromOutside: yes(ada))
    sam.host.openAfterLock()
    await sam.host.leave()
    two.clock.turn(to: 10, 22, 40)
    await sam.open()
    sam.host.openAfterLock()
    #expect(sam.host.toOpen == nil)
  }
  /// A notification may still be up after its sender was removed. Its tap leads to a page that
  /// offers no lock and names nobody.
  @Test func aNoteFromSomeoneSinceRemovedOffersNothing() async throws {
    let two = try await TwoFriends()
    two.clock.turn(to: 10, 19)
    #expect(await two.ada.send(.send(.goToBed, to: try two.samAtAdas)))
    await two.sam.open { !$0.goToBed.isEmpty }
    #expect(await two.sam.send(.takeDown(try two.adaAtSams)))
    let page = two.sam.page(PageID("go-to-bed"))
    #expect(page.main == nil && page.others.isEmpty)
    #expect(page.title?.text.contains("Adaline") != true)
  }
}
