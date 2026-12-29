import Foundation
import Promises

@testable import Friends
@testable import PostOffice
@testable import Sealing

extension Made {
  static let box = BoxAddress(number: "a box", publicKey: Data(repeating: 7, count: 32))
  static let pass = WritePass(secret: "a pass")
  static let seen = Seen(look: look, timeZone: "Asia/Kolkata", goesOutAt: time)
  static let hello = NoteContent.Hello(
    box: box, pass: pass, look: look, timeZone: "Asia/Kolkata", answering: "an answer")

  static var person: Person {
    var person = Person(
      name: "Quill", box: box, theirPass: pass, myPass: pass, isSure: true, seen: seen, since: night
    )
    person.owesHello = true
    person.linkPass = pass
    person.hasWritten = true
    person.unsentUntil = date
    person.greeted = night
    person.next = seen
    person.changesOn = next
    person.isGone = true
    person.told = seen
    person.remembered = bytes
    person.mustCheck = true
    person.isPinned = true
    person.isQuiet = true
    // It's on until someone turns it off.
    person.mayTellMe = false
    person.isNew = true
    person.bringsWindowOn = next
    person.goodnight = night
    person.notes = [.init(note: .bigDay, night: night, order: 5, zone: "Asia/Kolkata")]
    person.goToBed = night
    person.goToBedIsDone = true
    person.sent = [.init(note: .sleepIn, night: night, order: 6, zone: "Asia/Kolkata")]
    person.swaps = [.init(night: night, count: 3)]
    person.isNewest(8, about: .look)
    person.reads = 2
    return person
  }
  /// The same before anything has happened between them.
  static let newPerson: Person = {
    let pass = WritePass(secret: "another")
    return Person(
      name: "", box: BoxAddress(number: "another", publicKey: bytes), theirPass: pass,
      myPass: pass, isSure: false,
      seen: Seen(look: WindowLook(window: .rooftops, shape: .panes, frame: .white)),
      since: Night(year: 2025, month: 1, day: 2))
  }()

  static var friendsList: Circle {
    var circle = Circle()
    circle.box = box
    circle.place = .here
    circle.wish = .useMine
    circle.settings = FriendSettings(
      look: look, goodnight: .byItself, goesOutAt: time, mayTellMe: false, sharesTimeZone: false,
      showFirst: .myOrder([id(3)]))
    circle.people = [person]
    var owed = Remembered(person)
    owed.takingDown = true
    owed.mayTellMe = true
    circle.takingDown = [.init(friend: owed, isKept: true)]
    if let link = URL(string: "https://example.com/roofs/panes/white#made-up") {
      circle.asked = [
        .init(
          answer: "an answer", name: "Quill", pass: pass, link: link, made: night,
          shown: Seen(look: look, timeZone: "Asia/Kolkata", goesOutAt: time), isOver: true)
      ]
    }
    circle.answered = [
      .init(
        link: Invitation(look: look, box: box, pass: pass, timeZone: "Asia/Kolkata", answer: "one"),
        sent: night, held: true)
    ]
    circle.returning = [.init(id: "one", name: "Quill", hello: hello, linkPass: pass)]
    circle.unanswered = ["one": "Quill"]
    circle.left = [bytes]
    circle.hasLostLeft = true
    circle.checksAll = true
    let ask = TurnIns.Ask(friend: id(3), at: date, night: night)
    circle.turnIns = TurnIns(mine: [ask], theirs: [ask], agreed: ask, refused: [ask])
    circle.presents = [
      .init(
        id: "one", friend: id(3), window: .openSea, receipt: bytes, isGift: true, night: night,
        isPutAway: true)
    ]
    circle.given = [
      .init(friend: id(3), window: .openSea, receipt: bytes, again: date, wait: 6, isUnsent: true)
    ]
    circle.unread = ["letters": [.fields(["later": .whole(5)])]]
    circle.opened = ["one"]
    circle.extra = .chosen
    circle.mustClose = true
    circle.toRefuse = [pass]
    circle.toEnd = [pass]
    circle.toDrop = [box]
    circle.letters = [
      .init(content: .said(.bigDay, night: night), box: box, pass: pass, notAfter: date)
    ]
    return circle
  }
  static let remembered: Remembered = {
    var remembered = Remembered(person)
    remembered.takingDown = true
    return remembered
  }()

  static let boxState = BoxState(keys: PhoneKeys(), holder: "a phone", passes: ["one"], version: 3)
  static let madeKeys = MadeKeys(keys: PhoneKeys(), made: 5.5, maker: "a phone")
  static let removal = Removal(heard: true, ends: 4, keepsLinks: true)
  static let link = Link(pass: "one", ends: 4, maker: "a phone", known: 2)
  static let device = Device(
    alert: bytes, widget: bytes, untold: true, number: "one", moved: "two",
    others: ["three"],
    closing: ["four": 5.5])
  static var outbox: PostOffice.Outbox {
    var outbox = PostOffice.Outbox()
    outbox.letters = [
      .init(
        id: bytes, order: 5, content: bytes, shows: true, parts: 2, box: box, pass: pass,
        notAfter: date, gone: 1, sealed: bytes, sealedOn: 4, mayWait: true, isAnswer: true,
        isWritten: true, again: true)
    ]
    outbox.failingSince = date
    outbox.due = ["one": date]
    outbox.written = ["one": 5]
    outbox.left = ["one": [6]]
    return outbox
  }

  /// Nothing outside can fill it in, so it's read from what it would have written.
  static func inbox() throws -> Inbox {
    let note = Received(id: "one", sender: bytes, content: .hello(hello), order: 5, reads: 2)
    let noteText = String(decoding: try JSONEncoder().encode(note), as: UTF8.self)
    let text = """
      {"seen": {"one": 4}, "answered": {"one": "AQID"}, "toErase": ["one"],
       "pieces": {"one": {"runsOut": 4, "parts": 2, "have": {"1": "AQID"}, "hashes": ["one"]}},
       "held": [{"note": \(noteText), "until": 4, "hashes": ["one"]}],
       "kept": [{"name": "one", "sender": "AQID", "order": 5, "data": "AQID", "sent": 3, "until": 4,
                 "known": true}],
       "shut": [{"bytes": "AQID", "came": 5}]}
      """
    return try JSONDecoder().decode(Inbox.self, from: Data(text.utf8))
  }
}
