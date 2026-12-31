import CantSleepPages
import Foundation
import Pages
import Promises
import Words

/// Friends settings, and one friend's. Everything here is off limits once apps are locked.
extension FriendPages {
  static func settings(_ now: Snapshot) -> Page {
    let words = FriendWords()
    let mine = now.friendsNow.settings
    let ways = [
      Choice(Goodnight.whenITap.rawValue, words.whenITap),
      Choice(Goodnight.byItself.rawValue, words.byItself),
      Choice(Goodnight.never.rawValue, words.never),
    ]
    let hour =
      mine.goodnight == .byItself
      ? [Row("hour", words.lightGoesOut, end: .opens(Format.time(mine.goesOutAt).phrase))] : []
    let rows =
      [Row("window", words.shared.yourWindow)]
      + (now.friendsNow.friends.count > 1 ? [Row("order", words.whoShowsFirst)] : [])
      + (now.friendsNow.place == .off ? [] : [Row("off", words.turnOffRow)])
    return Page(
      .friendsSettings, .list, wayOut: .back, title: words.shared.friends,
      parts: [
        .smallHeading(words.sayGoodnight),
        .choices(id: "goodnight", ways, chosen: [mine.goodnight.rawValue], many: false),
        .rows(
          hour + [
            Row("may-tell", words.theyCanTellMe, end: .toggle(mine.mayTellMe)),
            Row("zone", words.showDayOrNight, end: .toggle(mine.sharesTimeZone)),
          ]),
        .rows(rows),
      ]
        + (now.friendsNow.friends.isEmpty ? [] : [.note(words.shared.goesWithinADay)])
        + notSaved(now))
  }

  static func lightOut(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    return Page(
      .lightOutTime, .list, wayOut: .back, title: words.whenLightOut, lead: words.everyNight,
      parts: [
        .timePicker(
          id: "hour", name: words.hour, value: lightOutHour(state, now), within: Numbers.lightOut),
        .note(words.friendSeesChange),
      ],
      main: PageButton("save-hour", words.shared.save, .main))
  }

  static func lightOutHour(_ state: State, _ now: Snapshot) -> TimeOfDay {
    Numbers.lightOut.nearest(state.hour ?? now.friendsNow.settings.goesOutAt)
  }

  static func isMyOrder(_ now: Snapshot) -> Bool {
    if case .myOrder = now.friendsNow.settings.showFirst { true } else { false }
  }

  static func showsFirst(_ now: Snapshot) -> Page {
    let words = FriendWords()
    let isMine = isMyOrder(now)
    let ways = [
      Choice("touch", words.mostInTouch, detail: words.swappedLately),
      Choice("mine", words.myOwnOrder, detail: words.dragThem),
    ]
    let rows = now.friendsNow.friends.map {
      Row(
        "pin-\($0.id.uuidString)", words.alone($0.called), end: .toggle($0.pinned),
        mark: isMine ? .handle : nil)
    }
    return Page(
      .whoShowsFirst, .list, wayOut: .back, title: words.whoShowsFirst,
      parts: [
        .choices(id: "first", ways, chosen: [isMine ? "mine" : "touch"], many: false),
        .smallHeading(words.alwaysInWidget), .rows(rows), .note(words.onlyYouSee),
      ] + notSaved(now))
  }

  // MARK: One friend

  static func options(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = current(state, now) else { return nobody(.friendOptions) }
    var rows = [Row("name", words.nameRow, end: .opens(words.alone(friend.called)))]
    if !friend.isQuiet {
      rows += [
        Row("pin", words.alwaysInWidget, end: .toggle(friend.pinned)),
        Row("tell", words.canTellMe(friend.called), end: .toggle(friend.mayTellMe)),
      ]
    }
    return Page(
      .friendOptions, .list, wayOut: .back, title: words.alone(friend.called),
      parts: [.rows(rows), .rows([Row("stop", words.stopWith(friend.called))])] + notSaved(now))
  }

  static func name(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = current(state, now) else { return nobody(.friendName) }
    return Page(
      .friendName, .list, wayOut: .back, title: words.theirName, lead: words.nameStays,
      parts: [
        .field(
          id: "name", value: state.name ?? (friend.called.isUnnamed ? "" : friend.name),
          prompt: words.theirName, spoken: false, opensTyping: true)
      ] + notSaved(now),
      main: PageButton("save-name", words.shared.save, .main))
  }

  static func stop(_ state: State, _ now: Snapshot) -> Page {
    let words = FriendWords()
    guard let friend = current(state, now) else { return nobody(.stopWithFriend) }
    let quiet = Choice("quiet", words.goQuiet, detail: words.stillSees(friend.called))
    let down = Choice("down", words.takeBothDown, detail: words.mayNotice(friend.called))
    let hasLinks = now.friendsNow.invited.contains { !$0.hasEnded }
    return Page(
      .stopWithFriend, .view, wayOut: .back, title: words.stopWithQuestion(friend.called),
      lead: words.noMoreNotes(friend.called),
      parts: [.rows([Row("safe", words.staySafe)])]
        + (hasLinks ? [.note(words.linksEnd)] : [])
        + [
          .choices(id: "stop", (friend.isQuiet ? [] : [quiet]) + [down], chosen: [], many: false)
        ])
  }

  /// The same at any hour, locked or not.
  static func safe(_ now: Snapshot) -> Page {
    let words = FriendWords()
    let us = [
      Row("us", words.inTheUS, detail: words.usLine, end: .leaves(.calls)),
      Row("us-text", words.textInstead, end: .leaves(.texts)),
    ]
    let canada = [
      Row("canada", words.inCanada, detail: words.canadaLine, end: .leaves(.opensSite))
    ]
    // Right under the sentence that says so, and only where that number answers.
    let call =
      emergencyNumber(now) == "911"
      ? [Part.button(PageButton("911", words.callEmergency, .main))] : []
    return Page(
      .stayingSafe, .list, wayOut: .back, title: words.staySafe, lead: words.inDanger,
      // Each country's ways are a group of their own, so a number is never read with the other's.
      parts: call + (isInCanada(now) ? [.rows(canada), .rows(us)] : [.rows(us), .rows(canada)])
        + [.note(words.noRecord)])
  }

  static func emergencyNumber(_ now: Snapshot) -> String? {
    HelpNumber.number(.emergency, in: HelpPlace(now.calendar.timeZone))
  }

  /// By the clock they're on, since nothing asks where they are.
  private static func isInCanada(_ now: Snapshot) -> Bool {
    [
      "America/Toronto", "America/Vancouver", "America/Montreal", "America/Edmonton",
      "America/Winnipeg", "America/Halifax", "America/Regina", "America/St_Johns",
      "America/Moncton", "America/Whitehorse", "America/Iqaluit", "America/Yellowknife",
    ].contains(now.calendar.timeZone.identifier)
  }

  static func turnOff(_ now: Snapshot) -> Page {
    let words = FriendWords()
    let isHere = now.friendsNow.place != .elsewhere
    return Page(
      .turnFriendsOff, .list, wayOut: .back, title: words.turnOffQuestion,
      lead: isHere ? words.allErased : words.onlyThisPhone,
      parts: [.note(words.windowsGiven)] + notSaved(now),
      main: PageButton("turn-off", words.turnOffRow, .delete),
      others: [PageButton("keep-friends", words.keepFriends, .quiet)])
  }
}
