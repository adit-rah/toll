import Foundation
import Promises
import Proof
import StandIns
import Synchronization

/// How a friends part might give away that someone is up.
enum Leak: Sendable { case receipts, lightOnWhenUp, sendsAtNight }

/// Where each phone is reached, as an invitation would tell the others.
final class Boxes: Sendable {
  private let held = Mutex<[Int: BoxAddress]>([:])
  func set(_ member: Int, _ box: BoxAddress) { held.withLock { $0[member] = box } }
  func box(_ member: Int) -> BoxAddress {
    held.withLock { $0[member] } ?? BoxAddress(number: "none", publicKey: Data())
  }
}

/// Who has been seen up, which only a leaky part would keep.
final class Up: Sendable {
  private let members = Mutex<Set<Int>>([])
  func saw(_ member: Int) { members.withLock { _ = $0.insert(member) } }
  func holds(_ member: Int) -> Bool { members.withLock { $0.contains(member) } }
}

/// Friends who say goodnight by leaving a note, through a post office in memory.
final class NotingFriends: FriendsPart {
  private struct Kept {
    var friends: [Friend] = []
    var goodnights: [UUID: Night] = [:]
    var note: (from: Friend, Note, night: Night)?
    /// Pressed in the small hours, waiting for the morning.
    var held: [(Note, to: Int)] = []
  }
  private let kept = Mutex(Kept())
  let me: Int
  let boxes: Boxes
  let person: Person
  let post: any PostPart
  let outbox: RecordingOutbox
  let lock: MovingLock
  let leak: Leak?
  let up: Up

  init(
    _ me: Int, _ person: Person, _ room: PostRoom, _ outbox: RecordingOutbox, _ leak: Leak?,
    _ up: Up, _ boxes: Boxes
  ) {
    self.boxes = boxes
    self.me = me
    self.person = person
    post = room.post(me)
    self.outbox = outbox
    lock = MovingLock(person)
    self.leak = leak
    self.up = up
  }

  func meet(_ others: [Person], at now: Date) async {
    for n in others.indices where n != me {
      try? await post.allow(WritePass(secret: "\(n)"))
      kept.withLock {
        $0.friends.append(
          Friend(
            id: Circles.friendID(n), name: "Friend \(n)",
            look: .init(window: .rooftops, shape: .panes, frame: .white),
            timeZone: others[n].timeZone, since: Night(year: 2026, month: 1, day: 1)))
      }
    }
  }

  private func quiet(at now: Date) -> Bool {
    leak != .sendsAtNight && person.calendar.component(.hour, from: now) < 5
  }

  func sendHeld(at now: Date) async {
    guard !quiet(at: now) else { return }
    let held = kept.withLock { kept in
      defer { kept.held = [] }
      return kept.held
    }
    for (note, member) in held { await leave(note, to: member, at: now) }
  }

  private func leave(_ note: Note, to member: Int, at now: Date) async {
    if quiet(at: now) {
      kept.withLock { $0.held.append((note, member)) }
      return
    }
    let night = Night(containing: now, in: person.calendar)
    var bytes = Data([
      UInt8(me), UInt8(Note.allCases.firstIndex(of: note) ?? 0), UInt8(night.year - 2000),
      UInt8(night.month), UInt8(night.day),
    ])
    bytes.append(Data(count: SealedNote.length - bytes.count))
    try? await post.leave(
      SealedNote(bytes: bytes, shows: note == .goToBed),
      in: boxes.box(member), pass: WritePass(secret: "\(me)"))
  }

  func collect(at now: Date) async {
    for sealed in (try? await post.collect()) ?? [] {
      let b = [UInt8](sealed.bytes.prefix(5))
      let from = Circles.friendID(Int(b[0]))
      let night = Night(year: 2000 + Int(b[2]), month: Int(b[3]), day: Int(b[4]))
      let note = Note.allCases[Int(b[1])]
      let show = kept.withLock { kept -> Bool in
        guard let friend = kept.friends.first(where: { $0.id == from }) else { return false }
        kept.note = (friend, note, Night(containing: now, in: person.calendar))
        if note == .goodnight { kept.goodnights[from] = night }
        return note == .goToBed
      }
      let night3 = Night(containing: now, in: person.calendar)
      let already = outbox.deliveries.filter {
        Night(containing: $0.when, in: person.calendar) == night3
      }
      if show, already.count < 3 {
        let message = Message(
          id: "go-to-bed-\(b[0])-\(b[4])", rank: .night, title: Phrase("Go to bed"),
          shows: DateInterval(start: now, duration: 3600), topics: [.friends])
        _ = await outbox.send(
          NotingFriends.approve(message), at: now, sound: !lock.status(at: now).isNight)
      }
    }
  }

  func friends(at now: Date) -> [Friend] { kept.withLock { $0.friends } }
  func myLook() -> WindowLook? { .init(window: .rooftops, shape: .panes, frame: .white) }
  func goodnight() -> Goodnight { .byItself }
  func showFirst() -> ShowFirst { .mostInTouch }
  func invite(_ name: String, at now: Date) async -> InviteAnswer { .notHere }
  func now(at now: Date) -> FriendsNow { FriendsNow(place: .here, friends: friends(at: now)) }
  func lookAgain(at now: Date) async {}

  func window(of friend: Friend, at now: Date) -> FriendWindow {
    var there = person.calendar
    there.timeZone = friend.timeZone.flatMap(TimeZone.init(identifier:)) ?? there.timeZone
    let hour: FriendWindow.Hour =
      switch there.component(.hour, from: now) {
      case 6..<11: .morning
      case 11..<17: .day
      case 17..<24: .evening
      default: .night
      }
    let night = Night(containing: now, in: there)
    var lit = kept.withLock { $0.goodnights[friend.id] != night }
    if leak == .lightOnWhenUp {
      let member = Int(friend.id.uuid.15) - 1
      if up.holds(member) { lit.toggle() }
    }
    return FriendWindow(look: friend.look, hour: hour, lightIsOn: lit)
  }

  func note(at now: Date) -> (from: Friend, Note)? {
    let night = Night(containing: now, in: person.calendar)
    return kept.withLock { kept in
      kept.note.flatMap { $0.night == night ? ($0.from, $0.1) : nil }
    }
  }

  func send(_ command: FriendCommand, at now: Date) async -> Bool {
    if case .send(let note, let id) = command {
      await leave(note, to: Int(id.uuid.15) - 1, at: now)
    }
    return true
  }

  func goodnightMayGo(at now: Date) async {
    for friend in friends(at: now) {
      await leave(.goodnight, to: Int(friend.id.uuid.15) - 1, at: now)
    }
  }
}

struct StandInCircle: Circle {
  let people: [Person]
  let parts: [NotingFriends]
  let leak: Leak?
  let boxes: Boxes

  init(_ people: [Person], _ room: PostRoom, _ outboxes: [RecordingOutbox], leak: Leak? = nil) {
    self.people = people
    self.leak = leak
    let up = Up()
    let boxes = Boxes()
    self.boxes = boxes
    parts = people.indices.map {
      NotingFriends($0, people[$0], room, outboxes[$0], leak, up, boxes)
    }
  }

  func meet(at now: Date) async {
    for (n, part) in parts.enumerated() {
      if let box = try? await part.post.openBox(deliverTo: nil, after: .startFresh) {
        boxes.set(n, box)
      }
    }
    for part in parts { await part.meet(people, at: now) }
  }
  func friends(_ member: Int) -> any FriendsPart { parts[member] }

  func happened(_ member: Int, _ event: PhoneEvent, at now: Date) async {
    let part = parts[member]
    part.lock.happened(event, at: now)
    await part.collect(at: now)
    // Only a timer sends what waited. Sending it when they pick the phone up would say when they did.
    if event == .woke { await part.sendHeld(at: now) }
    let status = part.lock.status(at: now)
    // By itself, at the usual time every night, whatever they did tonight.
    if event == .woke, let span = StandInLock(people[member]).status(at: now).span,
      abs(now.timeIntervalSince(span.lock)) < 1
    {
      await part.goodnightMayGo(at: now)
    }
    if event == .opened, leak == .receipts, status.isNight {
      for friend in part.friends(at: now) {
        _ = await part.send(.send(.talkTomorrow, to: friend.id), at: now)
      }
    }
  }

  func send(_ member: Int, _ command: LockCommand, at now: Date) async {
    parts[member].up.saw(member)
    _ = await parts[member].lock.send(command, at: now)
  }
}
