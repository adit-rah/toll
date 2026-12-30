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
    var parts = waiting(now) + notes(now) + [.rows([mine]), .friendWindows(tiles(now))]
    parts += links(now)
    if let looking { parts.append(.note(looking.note)) }
    return Page(
      .friends, .list, title: words.shared.friends, lead: lead,
      corner: PageButton("invite", words.invite), parts: parts + notSaved(now),
      main: looking?.main, others: looking.map { [$0.other] } ?? [], tab: .friends,
      over: FriendsDoor.over(now))
  }

  static func tiles(_ now: Snapshot) -> [FriendTile] {
    let words = FriendWords()
    return now.friendsNow.friends.compactMap { friend in
      guard let window = now.friendsNow.windows[friend.id] else { return nil }
      return FriendTile(
        id: friend.id, window: window, name: words.alone(friend.called),
        // Without their clock it would be this phone's, and that says nothing about them.
        detail: friend.timeZone == nil ? nil : words.there(window.hour))
    }
  }

  static func notesAgain(_ now: Snapshot, _ words: FriendWords) -> Phrase? {
    if now.lock.isNight { return now.lock.span.map { words.notesAgain(now.clock($0.unlock)) } }
    return words.notesAgain(Format.time(TimeOfDay(5)))
  }

  /// What asks for an answer, one card each.
  private static func waiting(_ now: Snapshot) -> [Part] {
    let words = FriendWords()
    let friends = now.friendsNow
    var cards: [Card] = []
    if let who = now.friend(friends.goToBed.first) {
      cards.append(Card(title: words.saysGoToBed(who.called), opens: "go-to-bed"))
    }
    if let ask = friends.turnIns.first(where: { $0.stage == .theyAsk }),
      let who = now.friend(ask.friend)
    {
      cards.append(
        Card(title: words.asksToTurnIn(who.called, now.clock(ask.at)), opens: "turn-in-ask"))
    }
    if let agreed = friends.turnIns.first(where: { $0.stage == .agreed && $0.at > now.now }),
      let who = now.friend(agreed.friend)
    {
      cards.append(
        Card(
          title: words.turningIn(who.called),
          detail: words.bothSaidYes(who.called, now.clock(agreed.at)), opens: "turn-in"))
    }
    if let lent = friends.lent, let who = now.friend(lent.friend) {
      cards.append(
        Card(
          title: words.lentYou(who.called, words.shared.windowName(lent.window)), opens: "lent"))
    }
    if let gift = friends.gifts.first {
      let who = now.friend(gift.friend)?.called ?? Called("")
      cards.append(
        Card(title: words.gaveYou(who, words.shared.windowName(gift.window)), opens: "given"))
    }
    return cards.map { .card($0) }
  }

  /// No times on them: they say what was written and by whom.
  private static func notes(_ now: Snapshot) -> [Part] {
    let words = FriendWords()
    let wrote = now.heard.compactMap { friend in
      now.friendsNow.notes[friend.id].map { (friend, $0) }
    }
    guard !wrote.isEmpty else { return [] }
    let rows = wrote.map {
      Row("from-\($0.id.uuidString)", words.alone($0.called), end: .nothing(words.text(of: $1)))
    }
    let title = now.usualHour < 12 ? words.whileYouSlept : words.theirNotes
    let left = greeted(now)
    guard let first = left.first else { return [.group(title, rows)] }
    let label = left.count == 1 ? words.morningTo(first.called) : words.morningTo(count: left.count)
    return [.group(title, rows), .button(PageButton("morning", label, .outline))]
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
      others: [PageButton("down", words.takeItDown, .outline)], tab: .friends)
  }

  private static func letBack(_ link: FriendsNow.Invited, _ now: Snapshot) -> Page {
    let words = FriendWords()
    let who = Called(link.name)
    return Page(
      .friends, .list, title: words.hangThis,
      lead: now.friendsNow.listWasLost ? words.mayHaveBeenDown(who) : words.wasDown(who),
      parts: [.note(words.nobodyIsTold)] + notSaved(now),
      main: PageButton("let-back", words.hangIt, .main),
      others: [PageButton("not-back", words.shared.noThanks, .outline)], tab: .friends)
  }
}
