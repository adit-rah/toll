import Foundation
import InvitePages
import Pages
import Promises

/// What each tap asks for. A command to a friend is the friends part's to carry out or refuse, and one
/// to the lock is sent only by the tap that says so.
extension FriendPages {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .tap(let id):
      if page == .friends { return onList(id, &state, now) }
      return tap(id, &state, now)
    case .choose(let what, let id): return choose(what, id, &state, now)
    case .toggle(let id, let on): return toggle(id, on, state, now)
    case .type("name", let text):
      state.name = text
      return []
    case .time("hour", let time):
      state.hour = time
      return []
    case .move(let id, let to): return move(id, to, now)
    default: return []
    }
  }

  private static func onList(_ id: String, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let friends = now.friendsNow
    if let friend = now.friend(UUID(uuidString: id)) {
      state = State(who: friend.id)
      return [.go(.oneFriend)]
    }
    switch id {
    case "invite", "window", "retry", "fresh", "here":
      var door = Invite.start(.friends, now)
      return Invite.tap(.tap(id), on: .friends, &door, now)
    case "go-to-bed": return [.go(.goToBed)]
    case "turn-in-ask": return [.go(.turnInAsk)]
    case "everyone":
      return toWish(state, now).map { .send(.friends(.send(.goodnight, to: $0.id))) }
    case "turn-in":
      state = State(who: friends.turnIns.first { $0.stage == .agreed }?.friend)
      return [.go(.turnInTogether)]
    case "lent": return [.go(.lentToYou)]
    case "given": return [.go(.givenToYou)]
    case "morning":
      return greeted(now).map { .send(.friends(.send(.goodMorning, to: $0.id))) }
    case "keep":
      guard let next = friends.toCheck.first else { return [] }
      let name = state.name ?? ""
      state.name = nil
      return [.send(.friends(.keep(next.id, named: name)))]
    case "down":
      guard let next = friends.toCheck.first else { return [] }
      state.name = nil
      return [.send(.friends(.takeDown(next.id)))]
    case "let-back", "not-back":
      return friends.wantsBack.first.map {
        [.send(.friends(.letBack($0.id, id == "let-back")))]
      } ?? []
    default: break
    }
    guard let link = (friends.invited + friends.unanswered).first(where: { "link-\($0.id)" == id })
    else { return [] }
    return [link.link.map { .share(.invitation($0)) } ?? .send(.friends(.endInvitation(link.id)))]
  }

  private static func tap(_ id: String, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let friends = now.friendsNow
    switch id {
    case "close": return [.close]
    case "more": return [.go(.moreForFriend)]
    case "options": return [.go(.friendOptions)]
    case "name":
      state.name = nil
      return [.go(.friendName)]
    case "stop": return [.go(.stopWithFriend)]
    case "safe": return [.go(.stayingSafe)]
    case "turn-in":
      state.time = nil
      return [.go(.turnInTogether)]
    case "give": return [.go(.giveWindow)]
    case "window": return [.go(.yourWindow)]
    case "order": return [.go(.whoShowsFirst)]
    case "off": return [.go(.turnFriendsOff)]
    case "hour":
      state.hour = nil
      return [.go(.lightOutTime)]
    case "911": return emergencyNumber(now) == "911" ? [.call("911")] : []
    case "us": return [.call("1-800-799-7233")]
    case "us-text": return [.text("88788")]
    case "canada": return URL(string: "https://sheltersafe.ca").map { [.openLink($0)] } ?? []

    case "goodnight", "goodMorning", "goToBed":
      return Note(rawValue: id).map { send($0, &state, now) } ?? []
    case "hear":
      return current(state, now).map { [.send(.friends(.hearAgain($0.id)))] } ?? []
    case "save-name":
      guard let friend = current(state, now) else { return [.back] }
      let name = state.name ?? friend.name
      state.name = nil
      return [.send(.friends(.nameThem(friend.id, name))), .back]
    case "save-hour":
      let hour = lightOutHour(state, now)
      state.hour = nil
      return [.send(.friends(.goOutAt(hour))), .back]
    case "turn-off": return [.send(.friends(.turnOff)), .close]
    case "keep-friends": return [.back]

    case "hang-lent":
      guard let lent = friends.lent else { return [.close] }
      return [
        .send(.window(.tryTonight(lent.window))), .send(.friends(.doneWithPresent(lent.id))),
        .close,
      ]
    case "keep-mine":
      return (friends.lent.map { [.send(.friends(.doneWithPresent($0.id)))] } ?? []) + [.close]
    case "hang-gift":
      guard let gift = friends.gifts.first else { return [.close] }
      guard now.owns(gift.window) else { return [] }
      return [
        .send(.window(.use(gift.window))), .send(.friends(.doneWithPresent(gift.id))), .close,
      ]
    case "save-gift":
      return (friends.gifts.first.map { [.send(.friends(.doneWithPresent($0.id)))] } ?? [])
        + [.close, .go(.allWindows)]
    case "lend-it":
      guard let friend = current(state, now), let window = lending(state, now) else { return [] }
      state.note = nil
      return [.send(.friends(.lend(window, to: friend.id))), .go(.sentToFriend)]
    case "lend": return [.go(.lendWindow)]
    default: return evening(id, &state, now)
    }
  }

  private static func evening(_ id: String, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    let friends = now.friendsNow
    switch id {
    case "lock":
      guard let who = friends.goToBed.first, now.mayLockForAFriend else { return [.close] }
      state = State(who: who)
      return [
        .send(.lock(.lockNow(from: .friend))), .send(.friends(.doneWithGoToBed(who))),
        .go(.sayGoodnight),
      ]
    case "not-yet":
      return (friends.goToBed.first.map { [.send(.friends(.doneWithGoToBed($0)))] } ?? [])
        + [.close]
    case "wish":
      return toWish(state, now).prefix(1).map { .send(.friends(.send(.goodnight, to: $0.id))) }
        + [.close]
    case "wish-all":
      return toWish(state, now).map { .send(.friends(.send(.goodnight, to: $0.id))) } + [.close]
    case "undo": return [.send(.lock(.undo(from: .app))), .close]

    case "ask":
      guard let friend = current(state, now), friends.mayWrite, let at = chosenTime(state, now)
      else { return [.back] }
      state.time = nil
      return [
        .send(.lock(.turnIn(at, with: friend.id))),
        .send(.friends(.askToTurnIn(at: at, with: friend.id))),
      ]
    case "again":
      state.time = chosenTime(state, now)
      return state.time == nil ? [.back] : []
    case "usual": return [.send(.lock(.useUsualTonight)), .back]
    case "refused":
      return (current(state, now).map { [.send(.friends(.doneWithTurnIn($0.id)))] } ?? []) + [.back]
    case "lock-then":
      guard let agreed = friends.turnIns.first(where: { $0.stage == .agreed }),
        now.mayTurnIn(at: agreed.at)
      else { return [.back] }
      return [.send(.lock(.turnIn(agreed.at, with: agreed.friend)))]
    case "yes", "not-tonight":
      guard let ask = friends.turnIns.first(where: { $0.stage == .theyAsk }) else {
        return [.close]
      }
      // A yes that can't be kept any more: the page now says why, and nobody is told no for them.
      if id == "yes", !mayAcceptTurnIn(with: ask.friend, now) { return [] }
      return answerTurnIn(with: ask.friend, yes: id == "yes", now) + [.close]
    default: return []
    }
  }

  private static func send(_ note: Note, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    guard let friend = current(state, now) else { return [.back] }
    state.note = note
    return [.send(.friends(.send(note, to: friend.id))), .go(.sentToFriend)]
  }

  private static func choose(
    _ what: String, _ id: String, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    let friends = now.friendsNow
    switch what {
    case "note": return Note(rawValue: id).map { send($0, &state, now) } ?? []
    case "time":
      state.time = now.turnInTimes.first { self.id(of: $0) == id }
      return []
    case "lend":
      state.window = WindowID(rawValue: id)
      return []
    case "give":
      guard let friend = current(state, now) else { return [.back] }
      return [.send(.window(.buy(.giftWindow(WindowID(rawValue: id), to: friend.id))))]
    case "goodnight":
      return Goodnight(rawValue: id).map { [.send(.friends(.sayGoodnight($0)))] } ?? []
    case "first":
      let order = id == "mine" ? ShowFirst.myOrder(friends.friends.map(\.id)) : .mostInTouch
      return [.send(.friends(.showFirst(order)))]
    case "stop":
      guard let friend = current(state, now) else { return [.close] }
      return [
        .send(.friends(id == "quiet" ? .goQuiet(friend.id) : .takeDown(friend.id))), .close,
      ]
    default: return []
    }
  }

  private static func toggle(_ id: String, _ on: Bool, _ state: State, _ now: Snapshot)
    -> [PageStep]
  {
    switch id {
    case "may-tell": return [.send(.friends(.mayTellMeToGoToBed(on)))]
    case "zone": return [.send(.friends(.shareTimeZone(on)))]
    case "pin": return current(state, now).map { [.send(.friends(.pin($0.id, on)))] } ?? []
    case "tell": return current(state, now).map { [.send(.friends(.mayTell($0.id, on)))] } ?? []
    default:
      return pinned(id).map { [.send(.friends(.pin($0, on)))] } ?? []
    }
  }

  private static func pinned(_ row: String) -> UUID? {
    row.hasPrefix("pin-") ? UUID(uuidString: String(row.dropFirst(4))) : nil
  }

  private static func move(_ id: String, _ to: Int, _ now: Snapshot) -> [PageStep] {
    guard let moved = pinned(id) else { return [] }
    var order = now.friendsNow.friends.map(\.id).filter { $0 != moved }
    order.insert(moved, at: min(max(to, 0), order.count))
    return [.send(.friends(.showFirst(.myOrder(order))))]
  }
}
