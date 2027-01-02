import Foundation
import Pages
import Promises
import Words

/// The Friends tab before there's anyone to show: not used yet, somewhere else, still being looked
/// for. A window that has just gone up opens over it.
public enum FriendsDoor {
  /// Nil when there are friends to show, which another feature draws. `above` and `below` are what it
  /// still has to show with nobody up: a gift, and links that were sent.
  public static func page(_ now: Snapshot, above: [Part] = [], below: [Part] = []) -> Page? {
    let friends = now.friendsNow
    if let page = unreachable(.friends, now, tab: .friends) { return page }
    if now.lock.isNight { return friends.friends.isEmpty ? later(.friends, tab: .friends) : nil }
    if let page = whereItIs(.friends, now, tab: .friends) { return page }
    guard friends.friends.isEmpty else { return nil }
    let words = InviteWords()
    return Page(
      .friends, .list, title: words.shared.friends, lead: words.hangNext,
      parts: above + [.framed([Mine.window(now)]), .rows([Row("window", words.changeWindow)])]
        + below + notSaved(now),
      main: PageButton("invite", words.invite, .main), tab: .friends)
  }

  public static func tap(_ input: PageInput, _ now: Snapshot) -> [PageStep] {
    // Once apps are locked, a phone left face up goes dark, and nothing here does anything.
    if now.lock.isNight { return input == .leftAlone ? [.fade] : [] }
    guard case .tap(let id) = input else { return [] }
    let begin = PageStep.send(.friends(.begin))
    switch id {
    case "invite":
      guard !now.friendsNow.isFull else { return [.go(.friendsFull)] }
      // The page first: a new box can take a minute.
      return [.send(.friends(.doneWithLink)), .go(.invite), begin]
    case "window": return [.go(.yourWindow), begin]
    case "retry": return [begin]
    case "fresh": return [.send(.friends(.startFresh))]
    case "here": return [.send(.friends(.useHere))]
    default: return []
    }
  }

  /// What the tab says under windows that are already up while Friends is still looked for here.
  public struct Waiting {
    public let lead: Phrase
    public let note: Phrase
    public let main: PageButton
    public let other: PageButton
  }

  /// What opens over the tab: a window that has just gone up.
  public static func over(_ now: Snapshot) -> PageID? {
    let friends = now.friendsNow
    guard !now.lock.isNight, friends.place == .here || friends.place == .looking else { return nil }
    return friends.justHung.first.flatMap { friends.windows[$0] } == nil ? nil : .hung
  }

  public static func waiting(_ now: Snapshot) -> Waiting? {
    guard now.friendsNow.place == .looking, !now.lock.isNight else { return nil }
    let words = InviteWords()
    return Waiting(
      lead: words.goesWhenReady, note: words.newHere,
      main: PageButton("fresh", words.startFresh, .main),
      other: PageButton("retry", words.tryAgain))
  }

  static func later(_ id: PageID, tab: Page.Tab?) -> Page {
    let words = InviteWords()
    return Page(
      id, tab == nil ? .view : .list, wayOut: tab == nil ? .close : nil,
      title: words.shared.friends,
      lead: words.forTheMorning, tab: tab)
  }

  /// What every page of Friends says in an app with no post office, at any hour, since it's no more
  /// there in the morning. Nil when there is one.
  public static func unreachable(_ id: PageID, _ now: Snapshot, tab: Page.Tab? = nil) -> Page? {
    guard now.friendsNow.place == .unreachable else { return nil }
    let words = InviteWords()
    return Page(
      id, tab == nil ? .view : .list, wayOut: tab == nil ? .close : nil,
      title: words.shared.friends,
      lead: words.notYet, parts: now.lock.isNight ? [] : [.framed([Mine.window(now)])], tab: tab)
  }

  /// Unread, looking or on their other iPhone, which holds on every page that needs Friends.
  static func whereItIs(_ id: PageID, _ now: Snapshot, tab: Page.Tab?) -> Page? {
    let words = InviteWords()
    let close: Page.WayOut? = tab == nil ? .close : nil
    switch now.friendsNow.place {
    case .off, .here: return nil
    case .unreachable: return unreachable(id, now, tab: tab)
    case .unread:
      return Page(
        id, tab == nil ? .view : .list, wayOut: close, title: words.shared.friends,
        lead: words.cantRead, tab: tab)
    case .looking:
      // Someone who has just hung a window has one to show while their own box is made.
      guard now.friendsNow.friends.isEmpty else { return nil }
      return Page(
        id, tab == nil ? .view : .list, wayOut: close, title: words.shared.friends,
        lead: words.stillLooking,
        parts: [.note(words.newHere)] + notSaved(now),
        main: PageButton("retry", words.tryAgain, .main),
        others: [PageButton("fresh", words.startFresh, .quiet)], tab: tab)
    case .elsewhere:
      // This is also what the phone it moved away from says.
      return Page(
        id, tab == nil ? .view : .list, wayOut: close, title: words.useHere,
        lead: words.onOtherPhone,
        parts: [.words(words.otherStops)] + notSaved(now),
        main: PageButton("here", words.useIt, .main), tab: tab)
    }
  }

  /// The window that has just gone up, next to their own. Nil when there's none to show.
  static func hung(_ id: PageID, _ now: Snapshot) -> Page? {
    let friends = now.friendsNow
    guard let new = friends.justHung.first, let theirs = friends.windows[new] else { return nil }
    let words = InviteWords()
    let typed = friends.friends.first { $0.id == new }?.name ?? ""
    let person = typed.isEmpty ? words.aFriend.text : typed
    let isFree = friends.mayChooseWindow
    let leave =
      isFree ? PageButton("later", words.later) : PageButton("seen", words.shared.done)
    // Their window is up here, but theirs can't have this one until this iPhone has a box.
    let isWaiting = friends.place == .looking
    let main =
      if isWaiting {
        PageButton("fresh", words.startFresh, .main)
      } else if isFree {
        PageButton("choose", words.chooseAWindow, .main)
      } else {
        PageButton("seen", words.shared.done, .main)
      }
    let waiting: [Part] = isWaiting ? [.words(words.goesWhenReady), .note(words.newHere)] : []
    return Page(
      id, .list, wayOut: .close, title: words.hungAWindow(person),
      parts: [.framed([Mine.window(now), theirs])] + waiting
        + (isFree && !isWaiting ? [.words(words.oneMore)] : []) + notSaved(now),
      main: main,
      others: isWaiting
        ? [PageButton("retry", words.tryAgain), leave] : isFree ? [leave] : [])
  }

  static func notSaved(_ now: Snapshot) -> [Part] {
    now.friendsNow.wasNotSaved ? [.note(InviteWords().phoneFull)] : []
  }
}

/// Their own window as it looks to a friend.
enum Mine {
  static func look(_ now: Snapshot) -> WindowLook {
    now.friendsNow.settings.look ?? WindowLook(window: now.window, shape: .panes, frame: .white)
  }

  static func window(_ now: Snapshot, _ look: WindowLook? = nil) -> FriendWindow {
    let hour: FriendWindow.Hour =
      switch now.calendar.component(.hour, from: now.now) {
      case 6..<11: .morning
      case 11..<18: .day
      case 18...: .evening
      default: .night
      }
    return FriendWindow(look: look ?? self.look(now), hour: hour, lightIsOn: hour != .night)
  }
}
