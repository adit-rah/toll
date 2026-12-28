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
      return take(hello, received, at: now, calendar, newPass)
    }
    guard let n = index(key: received.sender), !people[n].isGone, !people[n].isQuiet else { return }
    let id = people[n].id
    wroteBack(n)
    people[n].hasWritten = true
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
      // Or they have the pass that took the link's place, so the link's can stop.
      if let link = people[n].linkPass, link != people[n].myPass,
        mark == Self.mark(Data(people[n].myPass.secret.utf8))
      {
        toEnd.append(link)
        people[n].linkPass = nil
      }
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
  mutating func hear(_ received: Received, from n: Int) {
    if people[n].isNewest(received.order, about: .reads) { people[n].reads = received.reads }
  }

  mutating func setLook(
    _ look: WindowLook, of n: Int, _ order: UInt64, _ tonight: Night, _ calendar: Calendar
  ) {
    guard people[n].isNewest(order, about: .look) else { return }
    people[n].change(on: tonight, calendar) { $0.look = look }
  }

  mutating func setZone(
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
}

extension NoteContent {
  fileprivate var isAboutAWindow: Bool {
    switch self {
    case .hello, .window, .timeZone, .goesOutAt, .takeDown: true
    default: false
    }
  }
}
