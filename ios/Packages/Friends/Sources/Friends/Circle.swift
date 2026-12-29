import Foundation
import Promises

/// Everything the friends part keeps: one file, on this phone alone.
public struct Circle: Codable, Sendable, Equatable {
  /// A link made here. The secret in it names whoever answers.
  struct Asked: Codable, Sendable, Equatable {
    var answer: String
    var name: String
    var pass: WritePass
    /// To share again.
    var link: URL
    var made: Night
    /// The window as the link shows it, which is what whoever answers has been told.
    var shown: Seen?
    /// Its pass is no good any more.
    var isOver = false
  }
  /// Someone else's link, answered here and not sent yet.
  struct Answered: Codable, Sendable, Equatable {
    var link: Invitation
    /// The night the answer last went.
    var sent: Night?
    /// It went in the night, to be held. A tap by day takes it again, ahead of whatever is read now.
    var held: Bool?
  }
  struct Returning: Codable, Sendable, Equatable {
    var id: String
    var name: String
    var hello: NoteContent.Hello
    var linkPass: WritePass?
  }
  /// What this person said to one friend, until the post office has it.
  struct Letter: Codable, Sendable, Equatable {
    var content: NoteContent
    var box: BoxAddress
    var pass: WritePass
    var notAfter: Date
  }
  struct Gift: Codable, Sendable, Equatable {
    var id: String
    var friend: UUID
    var window: WindowID
    /// Kept only until this iPhone has checked it. It says when the giver was awake.
    var receipt: Data?
    var isGift = false
    var night: Night
    /// A gift stays after that, so it's still theirs.
    var isPutAway = false
  }
  /// A gift this person paid for, until their friend's phone has said that it has it.
  struct Given: Codable, Sendable, Equatable {
    var friend: UUID
    var window: WindowID
    var receipt: Data
    var again: Date
    var wait: Int
    /// Paid for in the night, and it hasn't gone once yet.
    var isUnsent: Bool?
  }
  enum Extra: String, Codable, Sendable { case none, owed, chosen }

  /// This person's own, on the iPhone that holds it.
  var box: BoxAddress?
  var place = Place.off
  var wish = Wish.none
  var settings = FriendSettings()
  var people: [Person] = []
  var asked: [Asked] = []
  var answered: [Answered] = []
  var returning: [Returning] = []
  /// Links answered here that nobody wrote back to: only the name, until it's put away.
  var unanswered: [String: String] = [:]
  /// Keys of people taken down, or who took theirs down. They never come back by themselves.
  var left: [Data] = []
  /// `left` isn't all of them: the list was lost, or this iPhone never had it. Whoever answers a link
  /// is asked about first.
  var hasLostLeft = false
  /// The list broke. Everyone iCloud brings back waits for a yes.
  var checksAll = false
  var turnIns = TurnIns()
  var presents: [Gift] = []
  /// Nothing here is ever shown: that a gift hasn't arrived says something about a friend.
  var given: [Given] = []
  /// Presents already here once, so one that comes again isn't there twice.
  var opened: [String] = []
  var extra = Extra.none
  /// Friends is off, and the server hasn't heard yet.
  var mustClose = false

  // Still to be told, in this order, whatever stops in between.
  var toRefuse: [WritePass] = []
  /// Of people nobody here removed: links waiting for others go on.
  var toEnd: [WritePass] = []
  /// Nothing written to them before now goes any more, not even what waits for the internet.
  var toDrop: [BoxAddress] = []
  var letters: [Letter] = []
  struct TakingDown: Codable, Sendable, Equatable {
    var friend: Remembered
    /// It's in iCloud.
    var isKept = false
  }
  var takingDown: [TakingDown] = []
  /// Entries of the lists above that this version couldn't read, as they were, by the list's name. A
  /// later version tries them again.
  var unread: [String: [Unread]]?

  enum Place: String, Codable, Sendable { case off, looking, elsewhere, here }
  /// What this person has asked for and is still to be done: they said yes to Friends here when there
  /// was no internet, or in the night. `look` goes no further than finding out where their friends are.
  enum Wish: String, Codable, Sendable { case none, look, useMine, startFresh }

  public init() {}

  /// Also someone who has just left. Until their window is gone, everything about them goes on as it
  /// was: anything that didn't would say that they were up.
  func index(_ id: UUID) -> Int? { people.firstIndex { $0.id == id } }
  func index(key: Data) -> Int? { people.firstIndex { $0.box.publicKey == key } }

  var isChecking: Bool { people.contains(where: \.mustCheck) }

  /// Whose notes are heard.
  var keys: Set<Data> { Set(people.filter { !$0.isQuiet && !$0.isGone }.map(\.box.publicKey)) }

  /// Friends whose entry can't be read. Their notes wait until it can, or until iCloud has brought them
  /// back.
  var waiting: Set<Data> {
    struct Known: Decodable { var box: BoxAddress }
    let keys = unread?["people"]?.compactMap { $0.read(Known.self)?.box.publicKey } ?? []
    return Set(keys.filter { index(key: $0) == nil && !left.contains($0) })
  }

  func isFull(on tonight: Night) -> Bool {
    people.count { !$0.isGone(on: tonight) } + asked.count { !$0.isOver } + returning.count
      >= Numbers.mostFriends
  }

  /// No place left for someone who has answered a link. The link may have stopped counting by then.
  var hasNoPlace: Bool { people.count { !$0.isGone } + returning.count >= Numbers.mostFriends }

  /// What friends are to be told of this person's window.
  func mine(_ calendar: Calendar) -> Seen? {
    settings.look.map {
      Seen(
        look: $0, timeZone: settings.sharesTimeZone ? calendar.timeZone.identifier : nil,
        goesOutAt: settings.goodnight == .byItself ? settings.goesOutAt : nil)
    }
  }

  /// Removing anyone ends every link still waiting: they may hold one.
  mutating func endLinks() {
    for n in asked.indices { asked[n].isOver = true }
  }

  /// Friends may go, and what they paid for stays.
  mutating func keepGifts(of old: Circle) {
    presents = old.presents.filter(\.isGift)
    for n in presents.indices { presents[n].isPutAway = true }
    opened = presents.map(\.id)
  }

  mutating func remember(left key: Data) {
    left.removeAll { $0 == key }
    left = left.suffix(Numbers.mostLeft - 1) + [key]
  }

  /// What time alone changes.
  mutating func pass(_ now: Date, _ calendar: Calendar) {
    let tonight = Night(containing: now, in: calendar)
    for n in people.indices {
      people[n].settle(on: tonight)
      if extra == .none, let from = people[n].bringsWindowOn, from <= tonight { extra = .owed }
      people[n].notes.removeAll {
        !Hours.shows($0.note, about: $0.night, from: $0.zone, at: now, calendar)
      }
      people[n].sent.removeAll { $0.night < tonight.adding(-1, in: calendar) }
    }
    toEnd += people.filter { $0.isGone(on: tonight) }.map(\.myPass)
    people.removeAll { $0.isGone(on: tonight) }
    let lastLink = tonight.adding(-Numbers.linkNights, in: calendar)
    for n in asked.indices where asked[n].made < lastLink { asked[n].isOver = true }
    // An ended link is said for as long again, and then it's gone.
    asked.removeAll { $0.made < lastLink.adding(-Numbers.linkNights, in: calendar) }
    let lastAnswer = lastLink.adding(-Numbers.linkRoom, in: calendar)
    // A link that has ended with nothing from them was used by someone else, or never read. Their
    // window goes with it: there's no telling which, or whether they only tapped nothing.
    for person in people where !person.isSure && person.since < lastAnswer {
      unanswered[person.id.uuidString] = person.name
      toEnd.append(person.myPass)
      answered.removeAll { $0.link.box == person.box }
    }
    people.removeAll { !$0.isSure && $0.since < lastAnswer }
    // Something written that was never handed over is marked, so whoever wrote it can tell.
    for letter in letters where letter.notAfter <= now && letter.content.isWritten {
      if let n = people.firstIndex(where: { $0.box == letter.box }) {
        people[n].unsentUntil = letter.notAfter
      }
    }
    letters.removeAll { $0.notAfter <= now }
    let here = Set(people.map(\.id))
    given.removeAll { !here.contains($0.friend) }
    turnIns.pass(now, tonight, calendar)
    presents.removeAll {
      !$0.isGift && $0.night < Hours.toCome(now, calendar)
    }
  }
}

// A field added from now on may be missing from a file, so it's read with `value(_:or:)`.
extension Circle {
  public init(from decoder: any Decoder) throws {
    self.init()
    let kept = try decoder.container(keyedBy: CodingKeys.self)
    box = try kept.decodeIfPresent(BoxAddress.self, forKey: .box)
    place = try kept.decode(Place.self, forKey: .place)
    mustClose = try kept.value(.mustClose, or: false)
    wish = (try? kept.value(.wish, or: Wish.none)) ?? Wish.none
    extra = (try? kept.value(.extra, or: Extra.none)) ?? Extra.none
    turnIns = (try? kept.value(.turnIns, or: TurnIns())) ?? TurnIns()
    unanswered = (try? kept.value(.unanswered, or: [:])) ?? [:]
    // Lost choices share nothing until they're made again.
    settings =
      (try? kept.value(.settings, or: FriendSettings()))
      ?? FriendSettings(mayTellMe: false, sharesTimeZone: false)

    hasLostLeft = (try? kept.value(.hasLostLeft, or: false)) ?? true
    checksAll = (try? kept.value(.checksAll, or: false)) ?? true
    var unread: [String: [Unread]] = [:]
    left = try kept.each(.left, unread: &unread)
    toRefuse = try kept.each(.toRefuse, unread: &unread)
    toEnd = try kept.each(.toEnd, unread: &unread)
    // One of them may be of someone who was taken down.
    if !unread.isEmpty { checksAll = true }
    people = try kept.each(.people, unread: &unread)
    if !unread.isEmpty { hasLostLeft = true }

    asked = try kept.each(.asked, unread: &unread)
    answered = try kept.each(.answered, unread: &unread)
    returning = try kept.each(.returning, unread: &unread)
    presents = try kept.each(.presents, unread: &unread)
    given = try kept.each(.given, unread: &unread)
    opened = try kept.each(.opened, unread: &unread)
    toDrop = try kept.each(.toDrop, unread: &unread)
    letters = try kept.each(.letters, unread: &unread)
    takingDown = try kept.each(.takingDown, unread: &unread)

    let before = (try? kept.value(.unread, or: [String: [Unread]]())) ?? [:]
    for (list, entries) in before {
      let still = entries.filter { !takeBack($0, to: CodingKeys(stringValue: list)) }
      unread[list] = Array((still + (unread[list] ?? [])).suffix(Numbers.mostUnread))
    }
    unread = unread.filter { !$0.value.isEmpty }
    self.unread = unread.isEmpty ? nil : unread
  }

  /// An earlier version couldn't read it. False if this one can't either. A link stays away, since it
  /// may have been ended meanwhile, and so does whatever was only for a night.
  private mutating func takeBack(_ entry: Unread, to list: CodingKeys?) -> Bool {
    switch list {
    case .left: return Self.add(entry, to: &left)
    case .toRefuse: return Self.add(entry, to: &toRefuse)
    case .toEnd: return Self.add(entry, to: &toEnd)
    case .takingDown: return Self.add(entry, to: &takingDown)
    case .people:
      guard var person = entry.read(Person.self) else { return false }
      if let n = index(key: person.box.publicKey) {
        // iCloud has brought them back, without their name.
        if people[n].name.isEmpty { people[n].name = person.name }
      } else if !left.contains(person.box.publicKey), !person.isGone {
        person.mustCheck = person.mustCheck || checksAll
        people.append(person)
      }
      return true
    case .presents:
      guard let gift = entry.read(Gift.self) else { return false }
      if gift.isGift, !presents.contains(where: { $0.id == gift.id }) {
        presents.append(gift)
      }
      return true
    default: return false
    }
  }

  private static func add<Value: Decodable>(_ entry: Unread, to list: inout [Value]) -> Bool {
    guard let value = entry.read(Value.self) else { return false }
    list.append(value)
    return true
  }
}

extension Circle.Gift {
  init(from decoder: any Decoder) throws {
    let kept = try decoder.container(keyedBy: CodingKeys.self)
    id = try kept.decode(String.self, forKey: .id)
    friend = try kept.decode(UUID.self, forKey: .friend)
    window = try kept.decode(WindowID.self, forKey: .window)
    receipt = try kept.decodeIfPresent(Data.self, forKey: .receipt)
    isGift = try kept.value(.isGift, or: receipt != nil)
    night = try kept.decode(Night.self, forKey: .night)
    isPutAway = try kept.value(.isPutAway, or: false)
  }
}
