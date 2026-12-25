import Foundation
import Proof
import Promises
import StandIns
import Synchronization

/// How a friends part might give away that someone is up.
enum Leak: Sendable { case receipts, lightOnWhenUp }

/// Who has been seen up, which only a leaky part would keep.
final class Up: Sendable {
  private let members = Mutex<Set<Int>>([])
  func saw(_ member: Int) { members.withLock { _ = $0.insert(member) } }
  func holds(_ member: Int) -> Bool { members.withLock { $0.contains(member) } }
}

/// Friends who say goodnight by leaving a note, through a post office in memory.
final class StandInFriendsPart: FriendsPart {
  private struct Kept {
    var friends: [Friend] = []
    var goodnights: [UUID: Night] = [:]
    var note: (from: Friend, Note, night: Night)?
  }
  private let kept = Mutex(Kept())
  let me: Int
  let person: Person
  let post: any PostPart
  let outbox: RecordingOutbox
  let lock: TimedLock
  let leak: Leak?
  let up: Up

  init(
    _ me: Int, _ person: Person, _ room: PostRoom, _ outbox: RecordingOutbox, _ leak: Leak?,
    _ up: Up
  ) {
    self.me = me
    self.person = person
    post = room.post(me)
    self.outbox = outbox
    lock = TimedLock(person)
    self.leak = leak
    self.up = up
  }

  func meet(_ others: [Person], at now: Date) async {
    _ = try? await post.openBox(deliverTo: nil)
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

  private func leave(_ note: Note, to member: Int, at now: Date) async {
    let night = Night(containing: now, in: person.calendar)
    var bytes = Data([
      UInt8(me), UInt8(Note.allCases.firstIndex(of: note) ?? 0), UInt8(night.year - 2000),
      UInt8(night.month), UInt8(night.day),
    ])
    bytes.append(Data(count: SealedNote.length - bytes.count))
    try? await post.leave(
      SealedNote(bytes: bytes, shows: note == .goToBed),
      in: BoxAddress(number: "box-\(member)", publicKey: Data()), pass: WritePass(secret: "\(me)"))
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
          StandInFriendsPart.approve(message), at: now, sound: !lock.status(at: now).isNight)
      }
    }
  }

  func friends(at now: Date) -> [Friend] { kept.withLock { $0.friends } }
  func myLook() -> WindowLook? { .init(window: .rooftops, shape: .panes, frame: .white) }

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
  let parts: [StandInFriendsPart]
  let leak: Leak?

  init(_ people: [Person], _ room: PostRoom, _ outboxes: [RecordingOutbox], leak: Leak? = nil) {
    self.people = people
    self.leak = leak
    let up = Up()
    parts = people.indices.map {
      StandInFriendsPart($0, people[$0], room, outboxes[$0], leak, up)
    }
  }

  func meet(at now: Date) async {
    for part in parts { await part.meet(people, at: now) }
  }
  func friends(_ member: Int) -> any FriendsPart { parts[member] }

  func happened(_ member: Int, _ event: PhoneEvent, at now: Date) async {
    let part = parts[member]
    part.lock.happened(event, at: now)
    await part.collect(at: now)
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
