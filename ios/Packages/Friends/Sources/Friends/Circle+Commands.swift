import Foundation
import Promises

extension Circle {
  /// What a command changes here. Whatever has to be told is written down in the same change, and goes
  /// after it's saved. False if it can't be done.
  mutating func carryOut(
    _ command: FriendCommand, at now: Date, in calendar: Calendar, pass newPass: () -> WritePass
  ) -> Bool {
    pass(now, calendar)
    let tonight = Night(containing: now, in: calendar)
    // Nobody is on the list yet for as long as someone on it has to be looked at.
    if isChecking, command.isToAFriend { return false }
    switch command {
    // These need the post office: see `FriendsDesk`.
    case .begin, .startFresh, .useHere, .turnOff, .invite, .openLink, .doneWithLink,
      .acceptInvitation:
      return false

    case .endInvitation(let id):
      unanswered[id] = nil
      toRefuse += asked.filter { $0.answer == id && !$0.isOver }.map(\.pass)
      asked.removeAll { $0.answer == id }
    case .letBack(let id, let yes): return letBack(id, yes, tonight, newPass)
    case .keep(let id, let name):
      return edit(id) {
        $0.name = Self.tidy(name)
        $0.mustCheck = false
      }
    case .sawHung(let id): return edit(id) { $0.isNew = false }
    case .choseWindow: extra = .chosen
    case .nameThem(let id, let name): return edit(id) { $0.name = Self.tidy(name) }
    case .pin(let id, let on): return edit(id) { $0.isPinned = on }
    case .mayTell(let id, let may): return edit(id) { $0.mayTellMe = may }
    case .goQuiet(let id): return goQuiet(id)
    case .hearAgain(let id): return hearAgain(id, newPass())
    case .takeDown(let id): return takeDown(id, newPass(), at: now)

    case .send(let note, let id): return send(note, to: id, at: now, calendar)
    case .doneWithGoToBed(let id): return edit(id) { $0.goToBedIsDone = true }
    case .askToTurnIn(let at, let id): return askToTurnIn(at, with: id, now: now, calendar)
    case .answerTurnIn(let id, let yes): return answerTurnIn(id, yes, now: now, calendar)
    case .doneWithTurnIn(let id): turnIns.refused.removeAll { $0.friend == id }
    case .lend(let window, let id):
      return write(
        .lend(window, night: Hours.toCome(now, calendar)), to: id, at: now, calendar,
        by: Hours.nextMidnight(now, calendar))
    case .give(let window, let receipt, let id):
      return give(window, receipt, to: id, at: now, calendar)
    case .doneWithPresent(let id):
      presents.removeAll { $0.id == id && !$0.isGift }
      for n in presents.indices where presents[n].id == id { presents[n].isPutAway = true }
    case .checkedGift(let id, let isReal):
      if isReal {
        for n in presents.indices where presents[n].id == id { presents[n].receipt = nil }
      } else {
        presents.removeAll { $0.id == id && $0.isGift }
      }

    case .setLook(let look): settings.look = look
    case .sayGoodnight(let how): settings.goodnight = how
    case .goOutAt(let time): settings.goesOutAt = time
    case .mayTellMeToGoToBed(let may): settings.mayTellMe = may
    case .showFirst(let order): settings.showFirst = order
    case .shareTimeZone(let on): settings.sharesTimeZone = on
    }
    return true
  }

  static func tidy(_ name: String) -> String {
    String(
      name.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(Numbers.longestName))
  }

  private mutating func edit(_ id: UUID, _ change: (inout Person) -> Void) -> Bool {
    guard let n = index(id) else { return false }
    change(&people[n])
    return true
  }

  // MARK: Leaving

  /// Nothing of theirs is heard and nothing goes to them, from this moment. Their phone isn't told: it
  /// goes on drawing this window by the clock.
  private mutating func goQuiet(_ id: UUID) -> Bool {
    guard let n = index(id), !people[n].isQuiet else { return false }
    people[n].isQuiet = true
    people[n].isPinned = false
    people[n].notes = []
    people[n].goToBed = nil
    cutOff(people[n])
    people[n].linkPass = nil
    return true
  }

  /// It has to reach them, at any hour and after any time offline: it's held, so it may.
  private mutating func takeDown(_ id: UUID, _ pass: WritePass, at now: Date) -> Bool {
    guard let n = index(id) else { return false }
    let person = people.remove(at: n)
    cutOff(person)
    remember(left: person.box.publicKey)
    var owed = Remembered(person)
    owed.takingDown = true
    owed.myPass = pass
    takingDown.append(TakingDown(friend: owed))
    tellTakenDown(owed, at: now)
    return true
  }

  /// Brought from another iPhone, where it may not have gone.
  mutating func takeDownAgain(_ owed: Remembered, at now: Date) {
    remember(left: owed.box.publicKey)
    guard !takingDown.contains(where: { $0.friend.box == owed.box }) else { return }
    takingDown.append(TakingDown(friend: owed, isKept: true))
    tellTakenDown(owed, at: now)
  }

  private mutating func tellTakenDown(_ owed: Remembered, at now: Date) {
    letters.append(
      Letter(
        content: .takeDown, box: owed.box, pass: owed.theirPass,
        notAfter: now.addingTimeInterval(Numbers.daysHeld * 86400)))
  }

  private mutating func cutOff(_ person: Person) {
    toRefuse.append(person.myPass)
    if let link = person.linkPass, link != person.myPass { toRefuse.append(link) }
    letters.removeAll { $0.box == person.box }
    toDrop.append(person.box)
    answered.removeAll { $0.link.box == person.box }
    // What they gave for good was paid for, and stays.
    presents.removeAll { $0.friend == person.id && !$0.isGift }
    turnIns.forget(person.id)
    endLinks()
  }

  /// A new pass, since the old one is no good for ever. They only see that notes come again.
  private mutating func hearAgain(_ id: UUID, _ pass: WritePass) -> Bool {
    guard let n = index(id), people[n].isQuiet else { return false }
    people[n].isQuiet = false
    // The one kept to remember them by while they were quiet.
    toEnd.append(people[n].myPass)
    people[n].myPass = pass
    people[n].owesHello = true
    return true
  }

  // MARK: Answering a link

  /// Their window goes up here at once, as the link shows it. False for this person's own link, and
  /// when there's no room.
  mutating func accept(
    _ link: Invitation, named name: String, look: WindowLook, at now: Date, in calendar: Calendar,
    pass newPass: () -> WritePass
  ) -> Bool {
    pass(now, calendar)
    let tonight = Night(containing: now, in: calendar)
    guard link.box != box else { return false }
    defer {
      if place == .off {
        place = .looking
        wish = .look
      }
    }
    if let n = index(key: link.box.publicKey), !people[n].isGone {
      settings.look = look
      if people[n].isQuiet {
        people[n].theirPass = link.pass
        answered.removeAll { $0.link.box == link.box }
        answered.append(Answered(link: link))
        return hearAgain(people[n].id, newPass())
      }
      return true
    }
    guard !isFull(on: tonight) else { return false }
    settings.look = look
    // They were taken down once, and this person has now chosen to answer them.
    left.removeAll { $0 == link.box.publicKey }
    people.removeAll { $0.box.publicKey == link.box.publicKey }
    letters.removeAll { $0.box == link.box }
    var person = Person(
      name: Self.tidy(name), box: link.box, theirPass: link.pass, myPass: newPass(),
      isSure: false, seen: Seen(look: link.look, timeZone: link.timeZone), since: tonight)
    person.isNew = true
    person.bringsWindowOn = tonight.adding(1, in: calendar)
    people.append(person)
    answered.append(Answered(link: link))
    return true
  }

  // MARK: Writing

  private mutating func send(_ note: Note, to id: UUID, at now: Date, _ calendar: Calendar) -> Bool
  {
    guard let n = index(id) else { return false }
    let night = Hours.night(of: note, at: now, calendar)
    let said = Person.Said(note: note, night: night, order: 0)
    // Said once a night. Again is no failure, and no second note.
    if people[n].sent.contains(said), !people[n].isQuiet { return Hours.mayWrite(now, calendar) }
    guard
      write(
        .said(note, night: night), to: id, at: now, calendar,
        // Tomorrow it would say that it was written in the night.
        by: Hours.nextMidnight(now, calendar))
    else { return false }
    people[n].sent.append(said)
    people[n].swapped(on: Night(containing: now, in: calendar), calendar)
    return true
  }

  /// Never to someone who was left quiet, and never in the night: not even to be kept until morning.
  mutating func write(
    _ content: NoteContent, to id: UUID, at now: Date, _ calendar: Calendar, by notAfter: Date
  ) -> Bool {
    guard place == .here, !isChecking, let n = index(id), !people[n].isQuiet,
      Hours.mayWrite(now, calendar)
    else { return false }
    letters.append(
      Letter(
        content: content, box: people[n].box, pass: people[n].theirPass, notAfter: notAfter))
    return true
  }

  private mutating func give(
    _ window: WindowID, _ receipt: Data, to id: UUID, at now: Date, _ calendar: Calendar
  ) -> Bool {
    guard place == .here, !isChecking, let n = index(id), !people[n].isQuiet else { return false }
    let isSent = write(
      .gift(window, receipt: receipt, again: false), to: id, at: now, calendar,
      by: now.addingTimeInterval(Numbers.daysToGo * 86400))
    let wait = Numbers.daysToGiveAgain
    // In the night it's kept, since it's paid for, and goes with the next thing sent to them.
    given.append(
      Given(
        friend: id, window: window, receipt: receipt,
        again: Self.days(wait, now, calendar),
        wait: wait,
        isUnsent: isSent ? nil : true))
    return true
  }

  /// The server keeps a gift for 2 days, and their phone doesn't say that it has it. It was paid
  /// for, so it goes again with what's sent to them, further apart each time.
  mutating func giveAgain(to boxes: Set<BoxAddress>, at now: Date, _ calendar: Calendar) {
    for n in given.indices where given[n].again <= now || given[n].isUnsent == true {
      guard let friend = index(given[n].friend), boxes.contains(people[friend].box) else {
        continue
      }
      let gift = given[n]
      guard
        write(
          .gift(gift.window, receipt: gift.receipt, again: gift.isUnsent != true), to: gift.friend,
          at: now, calendar, by: Self.days(1, now, calendar))
      else { continue }
      if gift.isUnsent == true {
        given[n].isUnsent = nil
        given[n].again = Self.days(gift.wait, now, calendar)
        continue
      }
      given[n].wait = min(gift.wait * 2, Numbers.mostDaysToGiveAgain)
      given[n].again = Self.days(given[n].wait, now, calendar)
    }
  }

  private static func days(_ count: Int, _ now: Date, _ calendar: Calendar) -> Date {
    calendar.date(byAdding: .day, value: count, to: now)
      ?? now.addingTimeInterval(Double(count) * 86400)
  }

  // MARK: Turning in together

  private mutating func askToTurnIn(
    _ at: Date, with id: UUID, now: Date, _ calendar: Calendar
  ) -> Bool {
    guard TurnIns.isSoon(at, now) else { return false }
    let ask = TurnIns.Ask(friend: id, at: at, night: Night(containing: at, in: calendar))
    let isYes = turnIns.theirs.contains { $0.friend == id && $0.at == at }
    let content: NoteContent =
      isYes
      ? .turnInAnswer(yes: true, at: at, night: ask.night) : .turnInAsk(at: at, night: ask.night)
    guard write(content, to: id, at: now, calendar, by: min(at, Hours.nextMidnight(now, calendar)))
    else { return false }
    _ = turnIns.ask(ask)
    return true
  }

  private mutating func answerTurnIn(
    _ id: UUID, _ yes: Bool, now: Date, _ calendar: Calendar
  ) -> Bool {
    // A time that has passed is gone from `theirs`, and nothing is written or said.
    guard let ask = turnIns.theirs.first(where: { $0.friend == id }),
      write(
        .turnInAnswer(yes: yes, at: ask.at, night: ask.night), to: id, at: now, calendar,
        by: min(ask.at, Hours.nextMidnight(now, calendar)))
    else { return false }
    if yes { turnIns.agree(ask) } else { turnIns.theirs.removeAll { $0.friend == id } }
    return true
  }
}

extension FriendCommand {
  /// What it changes shows on a friend's phone, or asks for one.
  fileprivate var isToAFriend: Bool {
    switch self {
    case .send, .askToTurnIn, .answerTurnIn, .lend, .give, .hearAgain, .letBack: true
    default: false
    }
  }
}
