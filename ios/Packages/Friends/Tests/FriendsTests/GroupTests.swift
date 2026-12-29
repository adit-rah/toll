import Foundation
import Promises
import Proof
import StandIns
import Synchronization
import Testing

@testable import Friends

/// The real part, in made-up groups that are watched twice: once asleep, and once up all night.
struct GroupTests {
  @Test func noGroupSaysWhoIsUp() async {
    let found = await Circles.run(20) { people, room, _ in RealCircle(people, room) }
    #expect(found.isEmpty, "\(found.prefix(5).map(\.description).joined(separator: "\n"))")
  }
}

private struct RealCircle: Proof.Circle {
  let clock: Clock
  let phones: [Phone]
  let room: PostRoom

  init(_ people: [StandIns.Person], _ room: PostRoom) {
    let clock = Clock(.distantPast)
    let office = StandInPostOffice()
    self.clock = clock
    self.room = room
    phones = people.map { Phone(office, clock, zone: $0.timeZone) }
  }

  /// At a time when it's day for each pair. The watch begins after it.
  func meet(at now: Date) async {
    let start = now.addingTimeInterval(-2 * 86400)
    for phone in phones {
      clock.now = await daytime(start, for: [phone])
      await phone.tap(.setLook(rooftops))
      #expect(await phone.tap(.begin))
    }
    for a in phones.indices {
      for b in phones.indices where b > a {
        clock.now = await daytime(start, for: [phones[a], phones[b]])
        do { try await Pair.hang(phones[a], phones[b], "\(b)", "\(a)") } catch {
          Issue.record(error)
        }
      }
    }
    clock.now = now
  }

  private func daytime(_ start: Date, for phones: [Phone]) async -> Date {
    for step in 0..<96 {
      let moment = start.addingTimeInterval(Double(step) * 1800)
      let isDay = phones.allSatisfy { phone in
        (5..<23).contains(
          calendar(phone.zone.withLock { $0 }).component(.hour, from: moment))
      }
      if isDay { return moment }
    }
    return start
  }

  func friends(_ member: Int) -> any FriendsPart { Numbered(circle: self, member: member) }

  func happened(_ member: Int, _ event: PhoneEvent, at now: Date) async {
    clock.now = now
    await phones[member].look()
    await tellRoom(member)
  }

  /// The friends part is never told what the lock did.
  func send(_ member: Int, _ command: LockCommand, at now: Date) async {}

  /// Whatever left the phone is judged by when it did.
  func tellRoom(_ member: Int) async {
    let left = phones[member].letters.state.withLock { state in
      let left = state.sent
      state.sent = []
      return left.filter { $0.at == clock.now }
    }
    for letter in left {
      // A "/" written as "\/" would make a length of chance, and a real note is padded to one size.
      let encoder = JSONEncoder()
      encoder.outputFormatting = .withoutEscapingSlashes
      let bytes = (try? encoder.encode(letter.content)) ?? Data()
      try? await room.post(member).leave(
        SealedNote(bytes: bytes, shows: false), in: letter.box, pass: WritePass(secret: "x"))
    }
  }

  /// The made-up groups call friends by number.
  func id(_ number: UUID, on member: Int) -> UUID {
    guard let other = phones.indices.first(where: { Circles.friendID($0) == number }) else {
      return number
    }
    return phones[member].now.friends.first { $0.name == "\(other)" }?.id ?? number
  }
}

private struct Numbered: FriendsPart {
  let circle: RealCircle
  let member: Int
  var desk: FriendsDesk { circle.phones[member].desk }

  func friends(at now: Date) -> [Friend] { desk.friends(at: now) }
  func myLook() -> WindowLook? { desk.myLook() }
  func goodnight() -> Goodnight { desk.goodnight() }
  func showFirst() -> ShowFirst { desk.showFirst() }
  func now(at now: Date) -> FriendsNow { desk.now(at: now) }
  func window(of friend: Friend, at now: Date) -> FriendWindow { desk.window(of: friend, at: now) }
  func note(at now: Date) -> (from: Friend, Note)? { desk.note(at: now) }
  func lookAgain(at now: Date) async { await desk.lookAgain(at: now) }

  func send(_ command: FriendCommand, at now: Date) async -> Bool {
    circle.clock.now = now
    var command = command
    if case .send(let note, let to) = command {
      command = .send(note, to: circle.id(to, on: member))
    }
    let sent = await desk.send(command, at: now)
    await circle.tellRoom(member)
    return sent
  }
}
