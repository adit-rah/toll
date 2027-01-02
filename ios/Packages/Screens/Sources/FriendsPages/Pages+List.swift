import Foundation
import InvitePages
import Pages
import Promises
import Words

/// The Friends tab.
extension FriendPages {
  static func friends(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    let friends = now.friendsNow
    if now.lock.isNight {
      if let door = FriendsDoor.page(now) { return door }
      return Page(
        .friends, .list, title: words.shared.friends, lead: notesAgain(now, words),
        parts: [.friendWindows(tiles(now))], tab: .friends)
    }
    // On their other iPhone, or not read yet: there's nobody here to be asked about.
    if friends.place != .elsewhere, friends.place != .unread {
      if let next = friends.toCheck.first { return check(next, state, now) }
      if let next = friends.wantsBack.first { return letBack(next, now) }
    }
    if let door = FriendsDoor.page(now, above: waiting(now), below: links(now)) { return door }

    let mine = Row(
      "window", words.shared.yourWindow,
      detail: words.shared.windowName(now.ownFriendWindow.look.window),
      mark: .window(now.ownFriendWindow))
    let looking = FriendsDoor.waiting(now)
    let closed = friends.mayWrite ? nil : notesAgain(now, words)
    let lead = friends.isOffline ? InviteWords().offline : looking?.lead ?? closed
    // Their own is the last of them: the page is about the others.
    var parts = waiting(now) + notes(now) + [.friendWindows(tiles(now))] + links(now)
    parts.append(.rows([mine]))
    if let looking { parts.append(.note(looking.note)) }
    let everyone =
      toWish(state, now).isEmpty || friends.friends.count < 2
      ? [] : [PageButton("everyone", words.goodnightEveryone, .quiet)]
    return Page(
      .friends, .list, title: words.shared.friends, lead: lead,
      corner: PageButton("invite", words.invite), parts: parts + notSaved(now),
      main: looking?.main, others: looking.map { [$0.other] } ?? everyone, tab: .friends,
      over: FriendsDoor.over(now))
  }

  static func tiles(_ now: Snapshot) -> [FriendTile] {
    let words = FriendWords()
    return now.friendsNow.friends.compactMap { friend in
      guard let window = now.friendsNow.windows[friend.id] else { return nil }
      // Without their clock it would be this phone's, and that says nothing about them.
      let there = friend.timeZone == nil ? nil : words.there(window.hour)
      return FriendTile(
        id: friend.id, window: window, name: words.alone(friend.called),
        detail: saidGoodnight(friend.id, now) ? words.saidGoodnight : there)
    }
  }

  /// Their goodnight is said under their window, from the afternoon until the night is over. In the
  /// morning it's a note like any other.
  static func saidGoodnight(_ friend: UUID, _ now: Snapshot) -> Bool {
    now.friendsNow.notes[friend] == .goodnight && (now.lock.isNight || now.usualHour >= 12)
  }

  static func notesAgain(_ now: Snapshot, _ words: FriendWords) -> Phrase? {
    if now.lock.isNight { return now.lock.span.map { words.notesAgain(now.clock($0.unlock)) } }
    return words.notesAgain(Format.time(TimeOfDay(5)))
  }

  /// What asks for an answer, one line each.
  private static func waiting(_ now: Snapshot) -> [Part] {
    let words = FriendWords()
    let friends = now.friendsNow
    var asks: [Row] = []
    if let who = now.friend(friends.goToBed.first) {
      asks.append(Row("go-to-bed", words.saysGoToBed(who.called)))
    }
    if let ask = friends.turnIns.first(where: { $0.stage == .theyAsk }),
      let who = now.friend(ask.friend)
    {
      asks.append(Row("turn-in-ask", words.asksToTurnIn(who.called, now.clock(ask.at))))
    }
    if let agreed = friends.turnIns.first(where: { $0.stage == .agreed && $0.at > now.now }),
      let who = now.friend(agreed.friend)
    {
      asks.append(
        Row(
          "turn-in", words.turningIn(who.called),
          detail: words.bothSaidYes(who.called, now.clock(agreed.at))))
    }
    if let lent = friends.lent, let who = now.friend(lent.friend) {
      asks.append(Row("lent", words.lentYou(who.called, words.shared.windowName(lent.window))))
    }
    if let gift = friends.gifts.first {
      let who = now.friend(gift.friend)?.called ?? Called("")
      asks.append(Row("given", words.gaveYou(who, words.shared.windowName(gift.window))))
    }
    return asks.isEmpty ? [] : [.rows(asks)]
  }

  /// No times on them: they say what was written and by whom.
  private static func notes(_ now: Snapshot) -> [Part] {
    let words = FriendWords()
    let wrote = now.heard.compactMap { friend in
      saidGoodnight(friend.id, now) ? nil : now.friendsNow.notes[friend.id].map { (friend, $0) }
    }
    guard !wrote.isEmpty else { return [] }
    let rows = wrote.map {
      Row("from-\($0.id.uuidString)", words.alone($0.called), end: .nothing(words.text(of: $1)))
    }
    let title = now.usualHour < 12 ? words.whileYouSlept : words.theirNotes
    let left = greeted(now)
    guard let first = left.first else { return [.group(title, rows)] }
    let label = left.count == 1 ? words.morningTo(first.called) : words.morningTo(count: left.count)
    return [.group(title, rows), .button(PageButton("morning", label, .quiet))]
  }

  /// Who wrote and hasn't been wished a good morning, while it's one.
  static func greeted(_ now: Snapshot) -> [Friend] {
    guard now.usualHour < 12, now.friendsNow.mayWrite else { return [] }
    return now.heard.filter {
      now.friendsNow.notes[$0.id] != nil && !now.hasSaid(.goodMorning, to: $0.id)
    }
  }

  private static func links(_ now: Snapshot) -> [Part] {
    let words = FriendWords()
    let all = now.friendsNow.invited + now.friendsNow.unanswered
    guard !all.isEmpty else { return [] }
    let rows = all.map { link in
      Row(
        "link-\(link.id)", words.alone(Called(link.name)),
        detail: link.link == nil ? words.linkEnded : words.linkWaits,
        end: link.link == nil ? .button(words.shared.ok) : .opens(nil))
    }
    return [.group(words.links, rows)]
  }

  /// One at a time, and nobody else shows until the last.
  private static func check(_ friend: Friend, _ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    let windows = now.friendsNow.windows[friend.id].map { [Part.framed([$0])] } ?? []
    return Page(
      .friends, .list, title: words.keepThis, lead: words.listLost,
      parts: windows + [
        .field(id: "name", value: state.name ?? "", prompt: words.theirName, spoken: false),
        .note(words.toLookAt(now.friendsNow.toCheck.count)),
      ] + notSaved(now),
      main: PageButton("keep", words.keepIt, .main),
      others: [PageButton("down", words.takeItDown, .quiet)], tab: .friends)
  }

  private static func letBack(_ link: FriendsNow.Invited, _ now: Snapshot) -> Page {
    let words = FriendWords()
    let who = Called(link.name)
    return Page(
      .friends, .list, title: words.hangThis,
      lead: now.friendsNow.listWasLost ? words.mayHaveBeenDown(who) : words.wasDown(who),
      parts: [.note(words.nobodyIsTold)] + notSaved(now),
      main: PageButton("let-back", words.hangIt, .main),
      others: [PageButton("not-back", words.shared.noThanks, .quiet)], tab: .friends)
  }
}
