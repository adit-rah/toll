import Foundation
import InvitePages
import Pages
import Promises
import Words

/// Friends once there are some: their windows, notes, turning in together, windows lent and given,
/// settings and leaving. Nothing on any page says that a friend is up, opened something or didn't
/// answer.
public enum FriendPages: Feature {
  public static let pages: [PageID] = [
    .friends, .oneFriend, .sentToFriend, .moreForFriend, .goToBed, .sayGoodnight, .turnInTogether,
    .turnInAsk, .turnedIn, .lendWindow, .giveWindow, .lentToYou, .givenToYou, .friendsSettings,
    .lightOutTime, .whoShowsFirst, .friendOptions, .friendName, .stopWithFriend, .stayingSafe,
    .turnFriendsOff,
  ]

  public struct State: Equatable, Sendable {
    var who: UUID?
    /// What was just sent, for the page that says so.
    var note: Note?
    var time: Date?
    var window: WindowID?
    var name: String?
    var hour: TimeOfDay?

    init(who: UUID? = nil, note: Note? = nil, name: String? = nil) {
      self.who = who
      self.note = note
      self.name = name
    }
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if id == .friends { return friends(state, now) }
    if id == .stayingSafe { return safe(now) }
    if let page = FriendsDoor.unreachable(id, now) { return page }
    // Tonight's, and all that's left to do after a lock.
    switch id {
    case .goToBed: return goToBed(now)
    case .sayGoodnight: return sayGoodnight(state, now)
    case .turnedIn: return turnedIn(now)
    case .oneFriend: return oneFriend(state, now)
    default: break
    }
    if now.lock.isNight { return later(id) }
    return switch id {
    case .sentToFriend: sent(state, now)
    case .moreForFriend: more(state, now)
    case .turnInTogether: turnIn(state, now)
    case .turnInAsk: turnInAsk(now)
    case .lendWindow: lend(state, now)
    case .giveWindow: give(state, now)
    case .lentToYou: lent(now)
    case .givenToYou: given(now)
    case .lightOutTime: lightOut(state, now)
    case .whoShowsFirst: showsFirst(now)
    case .friendOptions: options(state, now)
    case .friendName: name(state, now)
    case .stopWithFriend: stop(state, now)
    case .turnFriendsOff: turnOff(now)
    default: settings(now)
    }
  }

  /// Everything else can wait once apps are locked.
  static func later(_ id: PageID) -> Page {
    let words = FriendWords()
    return Page(id, .list, wayOut: .close, title: words.shared.friends, lead: words.forTheMorning)
  }

  /// A page about someone who isn't here any more.
  static func nobody(_ id: PageID) -> Page {
    let words = FriendWords()
    return Page(id, .list, wayOut: .close, title: words.shared.friends, lead: words.notHere)
  }

  static func current(_ state: State, _ now: Snapshot) -> Friend? {
    now.friend(state.who) ?? (state.who == nil ? now.friendsNow.friends.first : nil)
  }

  static func notSaved(_ now: Snapshot) -> [Part] {
    now.friendsNow.wasNotSaved ? [.note(FriendWords().phoneFull)] : []
  }
}

extension Friend {
  var called: Called { Called(name) }
}
