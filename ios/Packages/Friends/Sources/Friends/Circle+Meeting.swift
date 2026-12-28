import Foundation
import Promises

/// Two phones learning how to write to each other. Nothing here sends anything either.
extension Circle {
  // MARK: Meeting

  mutating func take(
    _ hello: NoteContent.Hello, _ received: Received, at now: Date, _ calendar: Calendar,
    _ newPass: () -> WritePass
  ) {
    let tonight = Night(containing: now, in: calendar)
    let link = asked.first { $0.answer == hello.answering }
    if let n = index(key: received.sender), !people[n].isGone {
      guard !people[n].isQuiet, people[n].isNewest(received.order, about: .box) else { return }
      people[n].box = hello.box
      people[n].theirPass = hello.pass
      if hello.answering == nil { thank(n, for: hello.pass, at: now) }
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
          people[n].linkPass = link.pass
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
      people[people.count - 1].linkPass = link.pass
    }
    for subject in [Person.Subject.box, .look, .timeZone] {
      people[people.count - 1].isNewest(received.order, about: subject)
    }
    hear(received, from: people.count - 1)
    asked.removeAll { $0.answer == link.answer }
  }

  /// Their phone has said how to write to it: they're told that this one has it, with the next thing
  /// tapped to them.
  private mutating func thank(_ n: Int, for pass: WritePass, at now: Date) {
    let thanks = NoteContent.gotGift(Self.mark(Data(pass.secret.utf8)))
    let box = people[n].box
    guard !letters.contains(where: { $0.content == thanks && $0.box == box }) else { return }
    letters.append(
      Letter(
        content: thanks, box: box, pass: pass,
        notAfter: now.addingTimeInterval(Numbers.daysToKeepThanks * 86400)))
  }

  /// Anyone who saw an invitation link holds its pass. Once a friend has written, the next thing
  /// tapped to them takes them a new one, again on a later night until they say they have it. The
  /// link's works until then, so that a lost note strands nobody.
  mutating func renewPasses(
    to boxes: Set<BoxAddress>, at now: Date, _ calendar: Calendar, pass newPass: () -> WritePass
  ) {
    guard Hours.mayWrite(now, calendar) else { return }
    let tonight = Night(containing: now, in: calendar)
    for n in people.indices {
      let person = people[n]
      guard boxes.contains(person.box), !person.isQuiet, !person.isGone, let link = person.linkPass
      else { continue }
      if link == person.myPass {
        guard person.hasWritten else { continue }
        people[n].myPass = newPass()
      } else if let greeted = person.greeted, greeted >= tonight {
        continue
      }
      people[n].owesHello = true
      people[n].greeted = tonight
    }
  }

  mutating func wroteBack(_ n: Int) {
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
    people[people.count - 1].linkPass = back.linkPass
    people[people.count - 1].owesHello = true
    return true
  }
}
