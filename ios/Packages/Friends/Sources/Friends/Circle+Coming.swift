import Foundation
import Promises

/// What has come from friends. Each may be handed over again after a crash, so taking one twice changes
/// nothing. Nothing here sends anything: what's written down to be said waits for a `Tap`.
extension Circle {
  mutating func take(
    _ received: Received, at now: Date, in calendar: Calendar, pass newPass: () -> WritePass
  ) {
    let tonight = Night(containing: now, in: calendar)
    if case .hello(let hello) = received.content {
      return take(hello, received, tonight, calendar, newPass)
    }
    guard let n = index(key: received.sender), !people[n].isGone, !people[n].isQuiet else { return }
    let id = people[n].id
    wroteBack(n)
    hear(received, from: n)
    // Until someone has said that they stay, only what keeps their window right is taken.
    if people[n].mustCheck, !received.content.isAboutAWindow { return }
    switch received.content {
    case .hello: break
    case .said(let note, let night):
      take(note, night, received.order, from: n, at: now, tonight, calendar)
    case .turnInAsk(let at, _):
      guard TurnIns.isSoon(at, now) else { return }
      turnIns.theyAsked(
        TurnIns.Ask(friend: id, at: at, night: Night(containing: at, in: calendar)))
    case .turnInAnswer(let yes, let at, _):
      guard at > now else { return }
      let ask = TurnIns.Ask(friend: id, at: at, night: Night(containing: at, in: calendar))
      if yes { turnIns.theySaidYes(to: ask) } else { turnIns.theySaidNo(to: ask) }
    case .lend(let window, let night):
      guard people[n].zone(for: .goodnight, about: night, at: now, calendar) != nil
      else { return }
      // Named for what it is, so the same one sent twice is one.
      let name = "\(id) \(window.rawValue) \(night.year)-\(night.month)-\(night.day)"
      // In the morning, one lent for the night that's over has ended.
      let coming = Hours.toCome(now, calendar)
      guard coming == tonight || night >= coming else { return }
      present(Gift(id: name, friend: id, window: window, night: coming))
    case .gift(let window, let receipt, _):
      // The same receipt is the same gift, however often it comes.
      let mark = Self.mark(receipt)
      present(
        Gift(
          id: "gift \(mark.base64EncodedString())", friend: id, window: window, receipt: receipt,
          isGift: true, night: tonight))
      guard opened.contains("gift \(mark.base64EncodedString())") else { return }
      // Only their phone reads it. It waits for something this person sends them: by itself it would
      // say that this phone had just been opened.
      let thanks = NoteContent.gotGift(mark)
      guard !letters.contains(where: { $0.content == thanks && $0.box == people[n].box }) else {
        return
      }
      letters.append(
        Letter(
          content: thanks, box: people[n].box, pass: people[n].theirPass,
          notAfter: now.addingTimeInterval(Numbers.daysToKeepThanks * 86400)))
    case .gotGift(let mark):
      given.removeAll { $0.friend == id && Self.mark($0.receipt) == mark }
    case .window(let look):
      setLook(look, of: n, received.order, tonight, calendar)
    case .timeZone(let zone):
      setZone(zone, of: n, received.order, tonight, calendar)
    case .goesOutAt(let time):
      if people[n].isNewest(received.order, about: .goesOutAt) {
        people[n].change(on: tonight, calendar) { $0.goesOutAt = time }
      }
    case .takeDown:
      guard people[n].isNewest(received.order, about: .box) else { return }
      people[n].isGone = true
      people[n].changesOn = tonight.adding(1, in: calendar)
      remember(left: people[n].box.publicKey)
    }
  }

  /// What their version understands, as they last said it.
  private mutating func hear(_ received: Received, from n: Int) {
    if people[n].isNewest(received.order, about: .reads) { people[n].reads = received.reads }
  }

  private mutating func setLook(
    _ look: WindowLook, of n: Int, _ order: UInt64, _ tonight: Night, _ calendar: Calendar
  ) {
    guard people[n].isNewest(order, about: .look) else { return }
    people[n].change(on: tonight, calendar) { $0.look = look }
  }

  private mutating func setZone(
    _ zone: String?, of n: Int, _ order: UInt64, _ tonight: Night, _ calendar: Calendar
  ) {
    guard people[n].isNewest(order, about: .timeZone) else { return }
    people[n].change(on: tonight, calendar) { $0.timeZone = zone }
  }

  /// What a gift is known by once its receipt is gone: a fingerprint nothing in it can be read out
  /// of. Four runs of FNV-1a, since this package loads nothing that hashes.
  static func mark(_ receipt: Data) -> Data {
    var mark = Data()
    for lane in UInt64(0)..<4 {
      var hash = 0xcbf2_9ce4_8422_2325 &+ lane &* 0x9e37_79b9_7f4a_7c15
      for byte in receipt { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
      withUnsafeBytes(of: hash.bigEndian) { for byte in $0 { mark.append(byte) } }
    }
    return mark
  }

  private mutating func present(_ gift: Gift) {
    guard !opened.contains(gift.id) else { return }
    // Apple may sign one purchase again with other bytes, and they hold a window once either way.
    if gift.isGift,
      presents.contains(where: {
        $0.isGift && !$0.isPutAway && $0.friend == gift.friend && $0.window == gift.window
      })
    {
      opened = opened.suffix(Numbers.mostSeen - 1) + [gift.id]
      return
    }
    // One window is lent at a time: the newest.
    if !gift.isGift { presents.removeAll { !$0.isGift } }
    // One that was put away stays, and takes nobody's place.
    guard presents.count(where: { !$0.isPutAway }) < Numbers.mostPresents else { return }
    opened = opened.suffix(Numbers.mostSeen - 1) + [gift.id]
    presents.append(gift)
  }

  private mutating func take(
    _ note: Note, _ night: Night, _ order: UInt64, from n: Int, at now: Date, _ tonight: Night,
    _ calendar: Calendar
  ) {
    guard let zone = people[n].zone(for: note, about: night, at: now, calendar),
      !people[n].notes.contains(where: { $0.note == note && $0.night == night })
    else { return }
    if note == .goToBed {
      if Hours.isThisEvening(night, from: zone, at: now, calendar) {
        takeGoToBed(from: n, at: now, tonight, calendar)
      }
      return
    }
    people[n].swapped(on: tonight, calendar)
    people[n].notes.append(
      Person.Said(note: note, night: night, order: order, zone: zone))
    people[n].notes.sort { $0.order < $1.order }
    if note == .goodnight { people[n].goodnight = max(people[n].goodnight ?? night, night) }
  }

  /// One from each friend a night, and 3 in all. Who sent one that isn't shown is never told.
  private mutating func takeGoToBed(
    from n: Int, at now: Date, _ tonight: Night, _ calendar: Calendar
  ) {
    guard settings.mayTellMe, people[n].mayTellMe, people[n].goToBed != tonight,
      Hours.showsGoToBed(taken: tonight, at: now, calendar),
      people.count(where: { $0.goToBed == tonight }) < Numbers.goToBedsANight
    else { return }
    people[n].goToBed = tonight
    people[n].goToBedIsDone = false
    people[n].swapped(on: tonight, calendar)
  }

  // MARK: Meeting

  private mutating func take(
    _ hello: NoteContent.Hello, _ received: Received, _ tonight: Night, _ calendar: Calendar,
    _ newPass: () -> WritePass
  ) {
    let link = asked.first { $0.answer == hello.answering }
    if let n = index(key: received.sender), !people[n].isGone {
      guard !people[n].isQuiet, people[n].isNewest(received.order, about: .box) else { return }
      people[n].box = hello.box
      people[n].theirPass = hello.pass
      hear(received, from: n)
      setLook(hello.look, of: n, received.order, tonight, calendar)
      setZone(hello.timeZone, of: n, received.order, tonight, calendar)
      // An answer to a link doesn't say that they have ours, when each answered the other's.
      if hello.answering == nil { wroteBack(n) } else { people[n].isSure = true }
      if let link, !link.isOver {
        // They may have lost our pass, and they hold the link's: it takes the other's place, and
        // nothing has to be said back. Not where we've answered theirs, which gives them one.
        if !answered.contains(where: { $0.link.box == people[n].box }) {
          toEnd.append(people[n].myPass)
          people[n].myPass = link.pass
          people[n].told = told(by: link, hello)
        }
        asked.removeAll { $0.answer == link.answer }
      }
      return
    }
    guard hello.answering != nil else { return }
    // The link is used up, and nobody is told.
    guard !hasNoPlace else { return close(link) }
    if hasLostLeft || left.contains(received.sender) {
      guard !returning.contains(where: { $0.hello.box == hello.box }) else { return }
      returning.append(
        Returning(id: received.id, name: link?.name ?? "", hello: hello, linkPass: link?.pass))
      if let link { asked.removeAll { $0.answer == link.answer } }
      return
    }
    // A link is answered once: after that there's nothing here by its name.
    guard let link else { return }
    // Its pass is theirs from here, so they've been told how to write. An ended one is no good.
    add(hello, named: link.name, tonight, link.isOver ? newPass() : link.pass)
    if link.isOver {
      people[people.count - 1].owesHello = true
    } else {
      people[people.count - 1].told = told(by: link, hello)
    }
    for subject in [Person.Subject.box, .look, .timeZone] {
      people[people.count - 1].isNewest(received.order, about: subject)
    }
    hear(received, from: people.count - 1)
    asked.removeAll { $0.answer == link.answer }
  }

  private mutating func wroteBack(_ n: Int) {
    let box = people[n].box
    people[n].isSure = true
    answered.removeAll { $0.link.box == box }
  }

  private func told(by link: Asked, _ hello: NoteContent.Hello) -> Seen? {
    link.shown ?? settings.look.map { Seen(look: $0) }
  }

  /// A link is answered once.
  private mutating func close(_ link: Asked?) {
    guard let link else { return }
    toRefuse.append(link.pass)
    asked.removeAll { $0.answer == link.answer }
  }

  private mutating func add(
    _ hello: NoteContent.Hello, named name: String, _ tonight: Night, _ pass: WritePass
  ) {
    people.removeAll { $0.box.publicKey == hello.box.publicKey }
    var person = Person(
      name: name, box: hello.box, theirPass: hello.pass, myPass: pass, isSure: true,
      seen: Seen(look: hello.look, timeZone: hello.timeZone), since: tonight)
    person.isNew = true
    person.bringsWindowOn = tonight
    people.append(person)
  }

  /// They hear nothing either way, and their link is used up either way.
  mutating func letBack(
    _ id: String, _ yes: Bool, _ tonight: Night, _ newPass: () -> WritePass
  ) -> Bool {
    guard let n = returning.firstIndex(where: { $0.id == id }) else { return false }
    let back = returning.remove(at: n)
    if let pass = back.linkPass { toRefuse.append(pass) }
    guard yes else { return true }
    // Their link's pass stays theirs, and the hello goes with this tap.
    toRefuse.removeAll { $0 == back.linkPass }
    left.removeAll { $0 == back.hello.box.publicKey }
    add(back.hello, named: back.name, tonight, back.linkPass ?? newPass())
    people[people.count - 1].owesHello = true
    return true
  }
}

extension NoteContent {
  fileprivate var isAboutAWindow: Bool {
    switch self {
    case .hello, .window, .timeZone, .goesOutAt, .takeDown: true
    default: false
    }
  }
}
