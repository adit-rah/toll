import Foundation
import Pages
import Promises

/// What the app asks Friends' pages from outside them. One part answers it.
@MainActor public protocol FriendDoors: HostedPart {
  /// What "Yes" or "Not tonight" does, tapped on a notification.
  func answer(turnInWith friend: UUID, yes: Bool, _ now: Snapshot) -> [PageStep]
  /// What opens as apps lock with the app on screen. Nil leaves whatever is there.
  func opensAsAppsLock(_ now: Snapshot) -> PageID?
}

/// What the app remembers between looks for the ways into Friends. None of it is saved.
struct FriendDoorsMemory {
  /// A link that was tapped, until the friends are read.
  var invitation: URL?
  /// Nil until the app has seen the lock since it came to the front.
  var wasLocked: Bool?
  /// The lock a page has already been opened for.
  var openedFor: Date?
}

extension AppHost {
  private var friendDoors: (any FriendDoors)? {
    keepers.lazy.compactMap { $0 as? any FriendDoors }.first
  }

  /// Opens the page for a link that was tapped, once the friends are read. With no post office there
  /// is nothing a link could do, so nothing opens. A later link takes an earlier one's place.
  public func openInvitation() async {
    guard isKnown, let link = doors.invitation, let friends = started.friends?.friends else {
      return
    }
    doors.invitation = nil
    let now = clock()
    guard friends.now(at: now).place != .unreachable else { return }
    _ = await friends.send(.openLink(link), at: now)
    toOpen = PageID("joining")
  }

  /// Called now and then while the app is on screen. A lock that was there already opens nothing.
  public func openAfterLock() {
    guard let part = friendDoors, let status = started.lock?.status(at: clock()) else { return }
    let was = doors.wasLocked
    doors.wasLocked = status.isLocked
    guard was == false, status.isLocked, let lock = status.span?.lock, doors.openedFor != lock
    else { return }
    guard let page = part.opensAsAppsLock(ownLook()) else { return }
    doors.openedFor = lock
    toOpen = page
  }

  /// A page led there itself, so it isn't opened a second time.
  func went(to page: PageID) {
    guard page == PageID("say-goodnight") || page == PageID("turned-in") else { return }
    doors.openedFor = started.lock?.status(at: clock()).span?.lock
  }

  /// "Yes" or "Not tonight" on a notification does what it does on the page: a yes locks this phone
  /// first, and one that can't be kept leaves a page to open and tells the friend nothing. False when
  /// the command is something else.
  func answeredOutside(_ command: AppCommand) async -> Bool {
    guard case .friends(.answerTurnIn(let friend, let yes)) = command, let part = friendDoors
    else { return false }
    while let more = await starter.rest(at: clock(), in: calendar()) { take(more) }
    let now = ownLook()
    guard now.friendsNow.place != .unreachable else { return true }
    for step in part.answer(turnInWith: friend, yes: yes, now) {
      switch step {
      case .send(let sent):
        if case .lock(let asked) = sent {
          let answer = await started.lock?.send(asked, at: clock())
          guard let answer, !answer.isRefused else {
            toOpen = PageID("turn-in-ask")
            return true
          }
          await started.messages?.messages.heard(sent, at: clock())
        } else {
          _ = await send(sent)
        }
      case .go(let page): toOpen = page
      default: break
      }
    }
    _ = snapshotForAll()
    await replan(appIsOpen: false)?.value
    return true
  }
}

extension LockAnswer {
  fileprivate var isRefused: Bool {
    if case .refused = self { true } else { false }
  }
}
