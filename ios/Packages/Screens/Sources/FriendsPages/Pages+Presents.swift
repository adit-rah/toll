import Foundation
import Pages
import Promises
import Words

/// Windows lent for a night and given for good.
extension FriendPages {
  /// Only what someone has and others don't: the free ones are on every phone.
  static func toLend(_ now: Snapshot) -> [OwnWindow] {
    (now.facts.value(.ownWindows, at: now.now) ?? []).filter {
      SharedWords().windowName($0.window) != nil
    }
  }

  static func prices(_ now: Snapshot) -> [WindowPrice] {
    (now.facts.value(.giftPrices, at: now.now) ?? []).filter {
      SharedWords().windowName($0.window) != nil
    }
  }

  static func lending(_ state: State, _ now: Snapshot) -> WindowID? {
    let own = toLend(now).map(\.window)
    return own.first { $0 == state.window } ?? own.first
  }

  static func lend(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = current(state, now) else { return nobody(.lendWindow) }
    guard !friend.isQuiet, now.friendsNow.mayWrite, let chosen = lending(state, now) else {
      return Page(
        .lendWindow, .list, wayOut: .back, title: words.lend(friend.called),
        lead: now.friendsNow.mayWrite ? words.nothingToLend : notesAgain(now, words))
    }
    let windows = toLend(now).compactMap { own in
      words.shared.windowName(own.window).map {
        WindowChoice(own.window, $0, detail: words.from(own.from))
      }
    }
    let name = words.shared.windowName(chosen) ?? words.lendAWindow
    return Page(
      .lendWindow, .list, wayOut: .back, title: words.lend(friend.called),
      lead: words.theirsTonight,
      parts: [.windows(id: "lend", windows, chosen: chosen)] + notSaved(now),
      main: PageButton("lend-it", words.lend(window: name), .main))
  }

  /// Apple's own sheet asks before anything is paid.
  static func give(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = current(state, now) else { return nobody(.giveWindow) }
    let windows = prices(now).compactMap { gift in
      words.shared.windowName(gift.window).map {
        WindowChoice(gift.window, $0, detail: gift.price.phrase)
      }
    }
    guard !friend.isQuiet, now.friendsNow.mayWrite, !windows.isEmpty else {
      return Page(
        .giveWindow, .list, wayOut: .back, title: words.give(friend.called), lead: words.shopClosed)
    }
    let news = now.facts.value(.giftNews, at: now.now).flatMap { news -> Phrase? in
      guard news.friend == friend.id else { return nil }
      return switch news.kind {
      case .sent: words.onItsWay(words.shared.windowName(news.window), to: friend.called)
      case .waiting: words.giftWaits
      case .failed: words.giftFailed
      case .unsaved: words.giftUnsaved
      }
    }
    return Page(
      .giveWindow, .list, wayOut: .back, title: words.give(friend.called),
      lead: news ?? words.theyKeepIt,
      parts: [.windows(id: "give", windows, chosen: nil)])
  }

  static func lent(_ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let lent = now.friendsNow.lent, let friend = now.friend(lent.friend) else {
      return nothingNew(.lentToYou)
    }
    return Page(
      .lentToYou, .whole, wayOut: .close,
      title: words.lentYou(friend.called, words.shared.windowName(lent.window)),
      lead: words.untilMorning, main: PageButton("hang-lent", words.hangItTonight, .main),
      others: [PageButton("keep-mine", words.keepMine, .outline)],
      picture: .window(lent.window, at: now.hourShown))
  }

  static func given(_ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let gift = now.friendsNow.gifts.first else { return nothingNew(.givenToYou) }
    // Whoever gave it may have gone since. It was paid for all the same.
    let who = now.friend(gift.friend)?.called ?? Called("")
    return Page(
      .givenToYou, .whole, wayOut: .close,
      title: words.gaveYou(who, words.shared.windowName(gift.window)),
      // Said only here: whoever gave it is never told.
      lead: now.had(gift.window) ? words.alreadyHadIt : words.yoursToKeep,
      // It can't go up before it counts as theirs, a moment after it comes.
      main: PageButton("hang-gift", words.hangIt, .main, enabled: now.owns(gift.window)),
      others: [PageButton("save-gift", words.saveForLater, .outline)],
      picture: .window(gift.window, at: now.hourShown))
  }

  private static func nothingNew(_ id: PageID) -> Page {
    let words = FriendWords()
    return Page(id, .list, wayOut: .close, title: words.shared.friends, lead: words.nothingNew)
  }
}

extension Snapshot {
  /// Theirs some other way than by a gift.
  fileprivate func had(_ window: WindowID) -> Bool {
    facts.value(.ownWindows, at: now)?.contains { $0.window == window && $0.from != .gift } ?? false
  }

  fileprivate var hourShown: TimeOfDay {
    let time = calendar.dateComponents([.hour, .minute], from: now)
    return TimeOfDay(time.hour ?? 0, time.minute ?? 0)
  }
}
