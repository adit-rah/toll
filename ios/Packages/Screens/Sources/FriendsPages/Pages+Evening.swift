import Foundation
import Pages
import Promises
import Words

/// "Go to bed", the goodnight after it, and turning in at the same time. A friend only ever asks: the
/// person's own tap is what locks.
extension FriendPages {
  static func goToBed(_ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = now.friend(now.friendsNow.goToBed.first) else {
      return Page(
        .goToBed, .list, wayOut: .close, title: words.shared.friends, lead: words.nobodySaysSo)
    }
    let title = words.saysGoToBed(friend.called)
    let window = now.friendsNow.windows[friend.id]
    let picture = window.map { Page.Picture.friend($0) }
    guard now.mayLockForAFriend, let span = now.lock.span else {
      let own = now.takesEarlierLocks ? nil : now.lockToCome.map { words.lockStays(now.clock($0)) }
      return Page(
        .goToBed, .view, wayOut: .close, title: title,
        lead: now.lock.isLocked ? words.alreadyLocked : own ?? words.cantLock,
        main: PageButton("not-yet", words.shared.close, .main), picture: picture,
        skyLight: window.map(light))
    }
    return Page(
      .goToBed, .view, wayOut: .close, title: title,
      lead: words.wouldLockUntil(now.clock(span.unlock)),
      main: PageButton("lock", words.shared.lockAppsNow, .main),
      others: [PageButton("not-yet", words.notYet, .quiet)], picture: picture,
      finePrint: words.isntTold(friend.called), skyLight: window.map(light))
  }

  /// Who hasn't been told goodnight, whoever this began with first.
  static func toWish(_ state: State, _ now: Snapshot) -> [Friend] {
    guard now.friendsNow.settings.goodnight == .whenITap, now.friendsNow.mayWrite,
      now.usualHour >= 12
    else { return [] }
    let left = now.heard.filter { !now.hasSaid(.goodnight, to: $0.id) }
    return left.filter { $0.id == state.who } + left.filter { $0.id != state.who }
  }

  static func sayGoodnight(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    // Nothing says "locked" before the lock does.
    let lead: Phrase =
      if now.lock.isLocked, let span = now.lock.span {
        words.lockedUntil(now.clock(span.unlock))
      } else {
        words.arentLocked
      }
    var parts: [Part] = []
    if case .locked(let locked) = now.lock.state, let until = locked.undoUntil, until > now.now {
      parts.append(.undo(id: "undo", words.undo, until: until))
    }
    let friends = toWish(state, now)
    guard let first = friends.first else {
      return Page(
        .sayGoodnight, .view, wayOut: .anywhere(words.tapToClose), title: words.goodnight,
        lead: lead, parts: parts)
    }
    return Page(
      .sayGoodnight, .view, title: words.goodnight, lead: lead, parts: parts,
      main: PageButton("wish", words.goodnightTo(first.called), .main),
      others: (friends.count > 1 ? [PageButton("wish-all", words.toEveryone, .quiet)] : [])
        + [PageButton("close", words.shared.close)])
  }

  // MARK: Turning in together

  static func turnIn(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    let agreed = now.friendsNow.turnIns.first { $0.stage == .agreed && $0.at > now.now }
    let who = now.friend(state.who) ?? now.friend(agreed?.friend) ?? current(state, now)
    guard let friend = who else { return nobody(.turnInTogether) }
    let called = friend.called
    let ask = now.friendsNow.turnIns.first { $0.friend == friend.id && $0.at > now.now }
    func page(
      _ title: Phrase, _ lead: Phrase, _ parts: [Part] = [], _ main: PageButton? = nil,
      _ others: [PageButton] = []
    ) -> Page {
      Page(
        .turnInTogether, .view, wayOut: .back, title: title, lead: lead,
        parts: parts + notSaved(now), main: main, others: others)
    }
    let locks = now.lockToCome.map { [Part.words(words.youLockAt(now.clock($0)))] } ?? []
    let usual = isMoved(now) ? [PageButton("usual", words.useMyUsual, .quiet)] : []
    let isAsking = state.time != nil
    switch ask?.stage {
    case .theyAsk: return self.ask(ask, now, id: .turnInTogether)
    case .agreed:
      guard let at = ask?.at else { break }
      // The yes may have come from a notification, or theirs after this phone's lock was changed.
      let isLate = (now.lockToCome.map { $0 > at } ?? false) && now.mayTurnIn(at: at)
      return page(
        words.turningIn(called), words.bothSaidYes(called, now.clock(at)), locks,
        isLate ? PageButton("lock-then", words.lockAt(now.clock(at)), .main) : nil, usual)
    case .notTonight:
      return page(
        words.turnInTogether, words.saidNotTonight(called), locks,
        PageButton("refused", words.shared.ok, .main), usual)
    case .asked where !isAsking:
      guard let at = ask?.at else { break }
      return page(
        words.turnInTogether, words.youAsked(called, now.clock(at)), [],
        PageButton("again", words.askAgain, .main), usual)
    default: break
    }
    let times = now.turnInTimes
    guard !friend.isQuiet, now.friendsNow.mayWrite, let own = times.last else {
      return page(words.turnInTogether, words.nothingLocks)
    }
    let chosen = chosenTime(state, now) ?? own
    let choices = times.map {
      Choice(
        id(of: $0), now.clock($0).phrase,
        detail: $0 == own && !isMoved(now) ? words.usualTime : nil)
    }
    return page(
      words.turnInTogether, words.sameMoment(called),
      [
        .choices(id: "time", choices, chosen: [id(of: chosen)], many: false),
        .note(words.yoursLock(called)),
      ], PageButton("ask", words.ask(called), .main))
  }

  static func id(of time: Date) -> String { "\(Int(time.timeIntervalSince1970))" }

  /// Their own, until they choose an earlier one themselves.
  static func chosenTime(_ state: State, _ now: Snapshot) -> Date? {
    let times = now.turnInTimes
    if let time = state.time, times.contains(time) { return time }
    return times.last
  }

  static func isMoved(_ now: Snapshot) -> Bool {
    if case .turnIn = now.lock.tonight { true } else { false }
  }

  static func turnInAsk(_ now: Snapshot) -> Page {
    ask(now.friendsNow.turnIns.first { $0.stage == .theyAsk }, now, id: .turnInAsk)
  }

  private static func ask(_ ask: FriendsNow.TurnIn?, _ now: Snapshot, id: PageID) -> Page {
    let words = FriendWords()
    guard let ask, let friend = now.friend(ask.friend) else {
      return Page(id, .list, wayOut: .close, title: words.shared.friends, lead: words.nobodyAsks)
    }
    let can = now.mayTurnIn(at: ask.at) && now.friendsNow.mayWrite
    let lead: Phrase =
      if !can {
        now.lockToCome.map { words.lockStays(now.clock($0)) } ?? words.tooEarly
      } else if let own = now.lockToCome, own < ask.at {
        words.lockAnyway(now.clock(own))
      } else {
        words.wouldLockThen
      }
    let no = PageButton("not-tonight", words.shared.notTonight, .quiet)
    return Page(
      id, .view, wayOut: .close, title: words.turnInWith(friend.called, now.clock(ask.at)),
      lead: lead, parts: notSaved(now),
      main: can ? PageButton("yes", words.shared.yes, .main) : nil, others: [no])
  }

  static func turnedIn(_ now: Snapshot) -> Page {
    let words = FriendWords()
    guard now.lock.isLocked, let lock = now.lock.span?.lock,
      let friend = now.turnedInWith, let theirs = now.friendsNow.windows[friend.id]
    else { return sayGoodnightPlain(now) }
    return Page(
      .turnedIn, .view, wayOut: .anywhere(words.tapToClose), title: words.goodnight,
      lead: words.youAnd(friend.called, now.clock(lock)),
      parts: [.framed([now.ownFriendWindow, theirs])])
  }

  private static func sayGoodnightPlain(_ now: Snapshot) -> Page {
    let words = FriendWords()
    let until = now.lock.span.map { words.lockedUntil(now.clock($0.unlock)) }
    return Page(
      .turnedIn, .view, wayOut: .anywhere(words.tapToClose), title: words.goodnight,
      lead: now.lock.isLocked ? until : words.arentLocked)
  }
}
