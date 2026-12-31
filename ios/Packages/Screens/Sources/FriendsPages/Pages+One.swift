import Foundation
import Pages
import Promises
import Words

/// One friend, what can be sent to them, and what happened to it.
extension FriendPages {
  static func oneFriend(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = current(state, now), let window = now.friendsNow.windows[friend.id] else {
      return nobody(.oneFriend)
    }
    let there: Phrase? = friend.timeZone == nil ? nil : words.itIs(window.hour)
    let more = Part.rows([Row("more", words.more(friend.called))])
    func page(_ lead: Phrase?, _ parts: [Part], _ main: PageButton?, _ others: [PageButton] = [])
      -> Page
    {
      Page(
        .oneFriend, .view, wayOut: .back, title: words.alone(friend.called), lead: lead,
        parts: parts, main: main, others: others, picture: .friend(window),
        skyLight: light(in: window))
    }
    if now.lock.isNight {
      return page(there, notesAgain(now, words).map { [.words($0)] } ?? [], nil)
    }
    if friend.isQuiet {
      return page(words.quietNow, [more], PageButton("hear", words.hearAgain, .main))
    }
    let wrote = now.friendsNow.notes[friend.id].map { [Part.words(words.theyWrote($0))] } ?? []
    guard now.friendsNow.mayWrite else {
      return page(there, wrote + (notesAgain(now, words).map { [.words($0)] } ?? []) + [more], nil)
    }
    if now.usualHour < 12 {
      return page(there, wrote + [more], PageButton("goodMorning", words.sayGoodMorning, .main))
    }
    return page(
      there, wrote + [more], PageButton("goodnight", words.sayGoodnight, .main),
      mayTell(friend, now) ? [PageButton("goToBed", words.tellThem, .quiet)] : [])
  }

  /// Their view with their light standing in it, while it's on.
  static func light(in window: FriendWindow) -> Page.SkyLight {
    window.lightIsOn ? .standing(Numbers.friendsLight) : .absent
  }

  /// Their phone takes it from noon on, by its own clock. By day there it would only be dropped.
  static func mayTell(_ friend: Friend, _ now: Snapshot) -> Bool {
    let hour = now.friendsNow.windows[friend.id]?.hour
    return friend.timeZone == nil || hour == .evening || hour == .night
  }

  /// Never that it arrived or was read: only that it has left here, or hasn't yet.
  static func sent(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    let close = PageButton("close", words.shared.close, .main)
    guard let friend = current(state, now) else { return nobody(.sentToFriend) }
    let window = now.friendsNow.windows[friend.id]
    func page(_ title: Phrase, _ lead: Phrase) -> Page {
      Page(
        .sentToFriend, .view, wayOut: .close, title: title, lead: lead, main: close,
        picture: window.map { .friend($0) }, skyLight: window.map(light))
    }
    if now.friendsNow.wasNotSaved { return page(words.notSent, words.phoneFull) }
    let isWritten = state.note.map { now.hasSaid($0, to: friend.id) } ?? true
    let isGone = isWritten && !now.friendsNow.stillSending.contains(friend.id)
    if isWritten || now.friendsNow.mayWrite {
      return page(
        isGone && !now.friendsNow.isOffline
          ? words.sentTo(friend.called) : words.onItsWay(friend.called), words.neverTold)
    }
    return page(words.notSent, notesAgain(now, words) ?? words.forTheMorning)
  }

  static func more(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = current(state, now) else { return nobody(.moreForFriend) }
    var parts: [Part] = now.friendsNow.unsent.contains(friend.id) ? [.note(words.notSent)] : []
    if !friend.isQuiet, now.friendsNow.mayWrite {
      let choices = notes(now).map { Choice($0.rawValue, words.text(of: $0)) }
      parts += [
        .heading(words.sendANote),
        .choices(id: "note", choices, chosen: [], many: false),
      ]
      var rows: [Row] = []
      if !now.turnInTimes.isEmpty { rows.append(Row("turn-in", words.turnInTogether)) }
      if !toLend(now).isEmpty { rows.append(Row("lend", words.lendAWindow)) }
      if !prices(now).isEmpty { rows.append(Row("give", words.giveAWindow)) }
      parts.append(.rows(rows + [Row("options", words.settings(for: friend.called))]))
    } else {
      if !friend.isQuiet { parts += notesAgain(now, words).map { [.words($0)] } ?? [] }
      parts.append(.rows([Row("options", words.settings(for: friend.called))]))
    }
    return Page(
      .moreForFriend, .list, wayOut: .back, title: words.more(friend.called), parts: parts)
  }

  /// "Good morning" is over by noon, wherever it's read.
  static func notes(_ now: Snapshot) -> [Note] {
    (now.usualHour < 12 ? [.goodMorning] : []) + [.bigDay, .sleepIn, .talkTomorrow]
  }
}
