import Foundation
import Promises
import Words

/// Making a window, sending it, and hanging the one that comes back.
public enum Invite: Feature {
  public static let pages: [PageID] = [
    .friends, .invite, .joining, .hung, .yourWindow, .shareWindow, .friendsFull,
  ]

  public struct State: Equatable, Sendable {
    /// What they're typing for whoever a link is for, or from.
    var name = ""
    /// The window as they're changing it, until "Done".
    var look: WindowLook?
    var film = false
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    // The night is for none of this: a window that went up can be seen in the morning.
    if now.lock.isNight && id != .friends { return FriendsDoor.later(id, tab: nil) }
    return switch id {
    case .invite: invite(state, now)
    case .joining: joining(state, now)
    case .hung: FriendsDoor.hung(.hung, now, tab: nil) ?? done(.hung, InviteWords().alreadyUp)
    case .yourWindow: editor(state, now)
    case .shareWindow: share(state, now)
    case .friendsFull: full()
    default: FriendsDoor.page(now) ?? tiles(now)
    }
  }

  /// The friends as they stand. The rest of Friends draws this tab in full.
  private static func tiles(_ now: Snapshot) -> Page {
    let words = InviteWords()
    let friends = now.friendsNow
    let tiles = friends.friends.compactMap { friend -> FriendTile? in
      guard let window = friends.windows[friend.id] else { return nil }
      let there: Phrase? =
        switch window.hour {
        case .morning: words.morningThere
        case .day: words.dayThere
        case .evening: words.eveningThere
        case .night: words.nightThere
        }
      return FriendTile(
        id: friend.id, window: window,
        name: friend.name.isEmpty ? words.aFriend : Phrase(friend.name),
        detail: friend.timeZone == nil ? nil : there)
    }
    let isWaiting = friends.place == .looking && !now.lock.isNight
    let lead: Phrase? =
      friends.isOffline ? words.offline : isWaiting ? words.goesWhenReady : nil
    return Page(
      .friends, .list, title: words.shared.friends, lead: lead,
      corner: now.lock.isNight ? nil : PageButton("invite", words.inviteShort),
      parts: [.friendWindows(tiles)] + (isWaiting ? [.note(words.newHere)] : [])
        + FriendsDoor.notSaved(now),
      main: isWaiting ? PageButton("fresh", words.startFresh, .main) : nil,
      others: isWaiting ? [PageButton("retry", words.tryAgain)] : [], tab: .friends)
  }

  private static func invite(_ state: State, _ now: Snapshot) -> Page {
    let words = InviteWords()
    let friends = now.friendsNow
    if let page = FriendsDoor.whereItIs(.invite, now, tab: nil), friends.place != .looking {
      return page
    }
    let card = Part.linkPreview(Mine.window(now), title: words.cardTitle, detail: words.cardDetail)
    if case .link(let link) = friends.newLink {
      let typed = friends.invited.first { $0.link == link }?.name ?? words.aFriend.text
      return Page(
        .invite, .list, wayOut: .back, title: words.invite, lead: words.linkFor(typed),
        parts: [card, .words(words.whatTheySee)],
        main: PageButton("share", words.chooseWho, .main),
        others: [PageButton("done", words.shared.done)])
    }
    if friends.isFull || friends.newLink == .full { return full(.invite) }
    let isReady = friends.place == .here && friends.mayWrite
    let looking: [Part] = friends.place == .looking ? [.note(words.newHere)] : []
    let trouble: Phrase? =
      if !friends.mayWrite || friends.newLink == .byDay {
        words.byDay
      } else if friends.place != .here {
        words.notReady
      } else if friends.newLink == .offline {
        words.tryOnline
      } else if friends.newLink == .notSaved || friends.wasNotSaved {
        words.phoneFull
      } else {
        nil
      }
    return Page(
      .invite, .list, wayOut: .back, title: words.invite, lead: words.getALink,
      parts: [
        card,
        .field(id: "name", value: state.name, prompt: words.theirName, spoken: false),
        .words(words.whatTheySee),
      ] + (trouble.map { [.note($0)] } ?? []) + looking,
      main: PageButton("make", words.makeLink, .main, enabled: isReady),
      // Looking again, or starting without what iCloud might still bring.
      others: friends.place == .here
        ? []
        : [PageButton("retry", words.tryAgain)]
          + (friends.place == .looking ? [PageButton("fresh", words.startFresh, .outline)] : []))
  }

  private static func joining(_ state: State, _ now: Snapshot) -> Page {
    let words = InviteWords()
    let friends = now.friendsNow
    if friends.place == .elsewhere || friends.place == .unread,
      let page = FriendsDoor.whereItIs(.joining, now, tab: nil)
    {
      return page
    }
    // "Hang mine" leads here without another page.
    if let page = FriendsDoor.hung(.joining, now, tab: nil) { return page }
    switch friends.joining {
    case .window(_, let theirs):
      let notes: [Part] =
        (friends.mayWrite ? [] : [.note(words.goesAfterNoon)]) + FriendsDoor.notSaved(now)
      return Page(
        .joining, .list, wayOut: .close, title: words.hangNextToTheirs,
        parts: [
          .framed([theirs, Mine.window(now)]), .words(words.eachOther), .note(words.theyWontSee),
          .field(id: "name", value: state.name, prompt: words.theirName, spoken: false),
        ] + notes,
        main: PageButton("hang", words.hangMine, .main),
        others: [PageButton("no", words.shared.noThanks)])
    case .ownLink: return done(.joining, words.ownLink, words.sendIt)
    case .alreadyFriends: return done(.joining, words.alreadyUp, button: words.seeFriends)
    case .full: return full(.joining)
    case .notALink: return done(.joining, words.deadLink)
    case nil: return done(.joining, words.shared.friends, words.tapTheLink)
    }
  }

  private static func done(
    _ id: PageID, _ title: Phrase, _ lead: Phrase? = nil, button: Phrase? = nil
  ) -> Page {
    Page(
      id, .list, wayOut: .close, title: title, lead: lead,
      main: PageButton("done", button ?? InviteWords().shared.done, .main))
  }

  private static func editor(_ state: State, _ now: Snapshot) -> Page {
    let words = InviteWords()
    let look = state.look ?? Mine.look(now)
    // The three that are free, and whichever this person already has up.
    var views: [WindowID] = [.rooftops, .openSea, .plainSky]
    for window in [Mine.look(now).window, now.window] where !views.contains(window) {
      views.append(window)
    }
    let shapes = [
      (WindowLook.Shape.plain, words.plain), (.panes, words.panes), (.arch, words.arch),
      (.round, words.round),
    ]
    let frames: [(WindowLook.Frame, Phrase)] = [
      (.night, words.night), (.white, words.white), (.wood, words.wood), (.blue, words.blue),
      (.red, words.red), (.green, words.green),
    ]
    return Page(
      .yourWindow, .list, wayOut: .back, title: words.yourWindow, lead: words.howTheySee,
      parts: [
        .framed([Mine.window(now, look)]),
        .windows(
          id: "view",
          views.compactMap { id in
            words.shared.windowName(id).map { WindowChoice(id, $0) }
          }, chosen: look.window, showing: .strip),
        .shapes(id: "shape", shapes.map { Choice($0.0.rawValue, $0.1) }, chosen: look.shape),
        .frameColors(id: "frame", frames.map { FrameColor($0.0, $0.1) }, chosen: look.frame),
      ] + FriendsDoor.notSaved(now),
      main: PageButton("keep", words.shared.done, .main))
  }

  private static func share(_ state: State, _ now: Snapshot) -> Page {
    let words = InviteWords()
    return Page(
      .shareWindow, .list, wayOut: .close, title: words.shareTitle,
      parts: [
        .preview(Mine.look(now).window, moves: state.film),
        .segments(
          id: "how", [Choice("picture", words.picture), Choice("film", words.film)],
          chosen: state.film ? "film" : "picture"),
        .note(words.nothingAbout),
      ],
      main: PageButton("share-window", words.shareIt, .main))
  }

  private static func full(_ id: PageID = .friendsFull) -> Page {
    let words = InviteWords()
    return Page(
      id, .whole, wayOut: .close, title: words.twenty, lead: words.takeOneDown,
      main: PageButton("see", words.seeFriends, .main))
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    // A page left open while the lock came has nothing to send.
    if now.lock.isNight { return input == .tap("done") ? [.close] : [] }
    let friends = now.friendsNow
    let name = state.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let called = name.isEmpty ? InviteWords().aFriend.text : name
    switch input {
    case .type("name", let typed): state.name = typed
    case .choose("view", let id): change(&state, now) { $0.window = WindowID(rawValue: id) }
    case .choose("shape", let id):
      change(&state, now) { $0.shape = WindowLook.Shape(rawValue: id) ?? $0.shape }
    case .choose("frame", let id):
      change(&state, now) { $0.frame = WindowLook.Frame(rawValue: id) ?? $0.frame }
    case .choose("how", let how): state.film = how == "film"
    case .tap("make"):
      state.name = ""
      // A link shows a window, so theirs is made the first time, as it looks on the card.
      let made: [PageStep] =
        friends.settings.look == nil ? [.send(.friends(.setLook(Mine.look(now))))] : []
      return made + [.send(.friends(.invite(called)))]
    case .tap("share"):
      // The link stays until "Done", so putting the share sheet away loses nothing.
      if case .link(let link) = friends.newLink { return [.share(.invitation(link))] }
    case .tap("hang"):
      guard case .window(let link, _) = friends.joining else { return [] }
      state.name = ""
      return [.send(.friends(.acceptInvitation(link, named: called, Mine.look(now))))]
    case .tap("no"): return [.send(.friends(.doneWithLink)), .close]
    case .tap("done"): return [.send(.friends(.doneWithLink)), .close]
    case .tap("choose"):
      return seen(friends) + [.go(.freeWindow)]
    case .tap("later"), .tap("seen"):
      return seen(friends) + (page == .friends ? [] : [.close])
    case .tap("keep"):
      let look = state.look ?? Mine.look(now)
      state.look = nil
      return [.send(.friends(.setLook(look))), .back]
    case .tap("share-window"):
      return [.share(.window(Mine.look(now).window, film: state.film))]
    case .tap("see"): return [.close]
    case .tap(let id):
      if friends.friends.contains(where: { $0.id.uuidString == id }) { return [.go(.oneFriend)] }
      return FriendsDoor.tap(input, now)
    default: break
    }
    return []
  }

  private static func change(
    _ state: inout State, _ now: Snapshot, _ edit: (inout WindowLook) -> Void
  ) {
    var look = state.look ?? Mine.look(now)
    edit(&look)
    state.look = look
  }

  private static func seen(_ friends: FriendsNow) -> [PageStep] {
    friends.justHung.first.map { [.send(.friends(.sawHung($0)))] } ?? []
  }
}
