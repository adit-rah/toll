import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import InvitePages

private let link = URL(string: "https://example.com/roofs/panes/white#secret")
private let sam = StandInFriends.some(1)[0]
private let theirs = FriendWindow(look: sam.look, hour: .evening, lightIsOn: true)

private func snapshot(_ friends: FriendsNow, hour: Int = 18) -> Snapshot {
  var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(hour, 20))
  now.friendsNow = friends
  return now
}

private func page(_ id: PageID, _ friends: FriendsNow, _ state: Invite.State = .init()) -> Page {
  Invite.page(id, state, snapshot(friends))
}

private func tap(
  _ id: String, on page: PageID, _ friends: FriendsNow, _ state: inout Invite.State
) -> [PageStep] {
  Invite.tap(.tap(id), on: page, &state, snapshot(friends))
}

@Test func theWordsKeepTheRules() {
  #expect(WordCheck.findings(in: InviteWords.self) == [])
}

@Test func nothingIsWrongOnAnyPage() {
  #expect(Robot(Invite.self).faults.sorted() == [])
}

@Test func beforeTheFirstFriendTheTabShowsTheirOwnWindowAndNothingTalksYet() {
  for place in [FriendsNow.Place.off, .here] {
    let page = page(.friends, FriendsNow(place: place))
    #expect(page.title?.text == "Friends")
    #expect(page.main?.label.text == "Invite a friend")
    #expect(page.others.map(\.label.text) == ["Change your window"])
  }
}

@Test func nothingBeginsUntilSomeoneAsks() {
  var state = Invite.State()
  let steps = tap("invite", on: .friends, FriendsNow(), &state)
  #expect(steps.last == .send(.friends(.begin)))
  #expect(steps.contains(.go(.invite)))
}

@Test func aNewLinkIsOfferedUntilTheyAreDoneWithIt() throws {
  let link = try #require(link)
  var state = Invite.State(name: "  Noor ")
  let here = FriendsNow(place: .here)
  // A link shows a window, so the first one makes theirs.
  let look = WindowLook(window: .rooftops, shape: .panes, frame: .white)
  #expect(
    tap("make", on: .invite, here, &state)
      == [.send(.friends(.setLook(look))), .send(.friends(.invite("Noor")))])
  state.name = "Noor"
  let looked = FriendsNow(place: .here, settings: FriendSettings(look: look))
  #expect(tap("make", on: .invite, looked, &state) == [.send(.friends(.invite("Noor")))])
  let made = FriendsNow(
    place: .here, invited: [.init(id: "1", name: "Noor", link: link, hasEnded: false)],
    newLink: .link(link))
  #expect(page(.invite, made).lead?.text == "The link for Noor is ready.")
  #expect(tap("share", on: .invite, made, &state) == [.share(.invitation(link))])
  #expect(
    tap("done", on: .invite, made, &state) == [.send(.friends(.doneWithLink)), .close])
}

@Test func noNameIsInWhatALinkShows() {
  let parts = page(.invite, FriendsNow(place: .here)).parts
  let cards = parts.compactMap { part -> String? in
    guard case .linkPreview(_, let title, let detail) = part else { return nil }
    return title.text + " " + detail.text
  }
  #expect(cards == ["A friend hung a window for you Hang yours next to it"])
}

@Test func theNightAndALostConnectionAreSaidAsWhatTheyAre() {
  let night = page(.invite, FriendsNow(place: .here, mayWrite: false))
  #expect(night.main?.enabled == false)
  #expect(
    night.parts.last == .note("It’s between midnight and 5 am. You can invite them later.".said))
  let offline = page(.invite, FriendsNow(place: .here, newLink: .offline))
  #expect(offline.parts.last == .note("No internet. Try again when you’re\u{a0}back.".said))
}

@Test func atTwentyThereIsNoRoom() {
  let full = FriendsNow(place: .here, isFull: true)
  var state = Invite.State()
  #expect(tap("invite", on: .friends, full, &state) == [.go(.friendsFull)])
  for id in [PageID.invite, .friendsFull] {
    #expect(page(id, full).title?.text == "You have 20 windows\u{a0}up.")
  }
  #expect(page(.joining, FriendsNow(joining: .full)).title?.text == "You have 20 windows\u{a0}up.")
}

@Test func whatEveryOpenedLinkComesTo() throws {
  let link = try #require(link)
  let cases: [(FriendsNow.Joining?, String)] = [
    (.window(link, theirs), "Hang your window next to\u{a0}theirs?"),
    (.ownLink, "You made this link."),
    (.alreadyFriends(sam.id), "Your windows are already up."),
    (.notALink, "This link doesn’t open a window."),
    (nil, "Friends"),
  ]
  for (joining, title) in cases {
    #expect(page(.joining, FriendsNow(joining: joining)).title?.text == title)
  }
}

@Test func hangingOneUsesTheNameTheyTypedOrNone() throws {
  let link = try #require(link)
  let joining = FriendsNow(joining: .window(link, theirs))
  let look = WindowLook(window: .rooftops, shape: .panes, frame: .white)
  var state = Invite.State()
  #expect(
    tap("hang", on: .joining, joining, &state)
      == [.send(.friends(.acceptInvitation(link, named: "Friend", look)))])
  #expect(
    tap("no", on: .joining, joining, &state) == [.send(.friends(.doneWithLink)), .close])
}

@Test func aWindowJustHungIsShownOnceAndTheFreeOneOnlyTheFirstTime() {
  let hung = FriendsNow(
    place: .here, friends: [sam], windows: [sam.id: theirs], justHung: [sam.id],
    mayChooseWindow: true)
  for id in [PageID.friends, .hung, .joining] {
    #expect(page(id, hung).title?.text == "Friend 1 hung a window.")
  }
  var state = Invite.State()
  let saw = PageStep.send(.friends(.sawHung(sam.id)))
  #expect(tap("choose", on: .hung, hung, &state) == [saw, .go(.freeWindow)])
  #expect(tap("later", on: .friends, hung, &state) == [saw])
  var again = hung
  again.mayChooseWindow = false
  #expect(page(.friends, again).main?.label.text == "Done")
}

@Test func theOtherPhoneAndTheLongLookAreSaid() {
  let elsewhere = FriendsNow(place: .elsewhere)
  for id in [PageID.friends, .invite, .joining] {
    #expect(page(id, elsewhere).title?.text == "Use Friends on this iPhone?")
  }
  var state = Invite.State()
  #expect(tap("here", on: .friends, elsewhere, &state) == [.send(.friends(.useHere))])
  let looking = page(.friends, FriendsNow(place: .looking))
  #expect(looking.lead?.text.hasPrefix("Still looking for your friends.") == true)
  #expect(looking.others.map(\.label.text) == ["Start fresh"])
}

@Test func theTabWithoutTheInternetSaysSoAndKeepsTheWindows() {
  let off = FriendsNow(
    place: .here, friends: [sam], windows: [sam.id: theirs], isOffline: true)
  let page = page(.friends, off)
  #expect(page.lead == InviteWords().offline)
  #expect(page.corner?.label.text == "Invite")
  #expect(FriendsDoor.page(snapshot(off)) == nil)
}

@Test func theirWindowChangesOnlyWithDone() {
  var state = Invite.State()
  let here = FriendsNow(place: .here)
  _ = Invite.tap(.choose("shape", "arch"), on: .yourWindow, &state, snapshot(here))
  _ = Invite.tap(.choose("view", "sea"), on: .yourWindow, &state, snapshot(here))
  _ = Invite.tap(.choose("frame", "wood"), on: .yourWindow, &state, snapshot(here))
  let look = WindowLook(window: .openSea, shape: .arch, frame: .wood)
  #expect(
    tap("keep", on: .yourWindow, here, &state) == [.send(.friends(.setLook(look))), .back])
}

@Test func theFilmIsSharedWhenTheyPickIt() {
  var state = Invite.State()
  let here = FriendsNow(place: .here)
  _ = Invite.tap(.choose("how", "film"), on: .shareWindow, &state, snapshot(here))
  #expect(
    tap("share-window", on: .shareWindow, here, &state)
      == [.share(.window(.rooftops, film: true))])
}

@Test func onceAppsAreLockedThereIsNothingToDoAndItGoesDark() {
  var now = snapshot(FriendsNow(place: .here, friends: [sam], windows: [sam.id: theirs]))
  now.lock = LockStatus(
    .locked(Locked(since: now.now)), span: nil, apps: 6, unlocksLeft: 3, version: 1)
  var state = Invite.State()
  for id in Invite.pages {
    #expect(Invite.page(id, state, now).main == nil)
    #expect(Invite.tap(.leftAlone, on: id, &state, now) == [.fade])
    #expect(Invite.tap(.tap("invite"), on: id, &state, now) == [])
  }
}

extension String {
  fileprivate var said: Phrase { Phrase(self) }
}
