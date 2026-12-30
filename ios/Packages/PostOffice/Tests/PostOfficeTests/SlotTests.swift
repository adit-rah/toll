import Foundation
import Promises
import Sealing
import Testing

@testable import PostOffice

/// Held or not must not depend on the hour, nor may anything inside.
struct SlotTests {
  private let theirs = PhoneKeys()

  private func box() throws -> BoxAddress {
    BoxAddress(number: "AAAAAAAAAAAAAAAAAAAAAA", publicKey: try theirs.publicKey())
  }

  private func left(_ server: Stub) throws -> [[String: Any]] {
    try server.asked.filter { $0.path == "/leave" }.map { asked in
      let fields = try JSONSerialization.jsonObject(with: Data(asked.fields.utf8))
      return try #require(fields as? [String: Any])
    }
  }

  @Test(arguments: [14, 2])
  func aNoteThatCanWaitIsHeldWhateverTheHour(hour: Int) async throws {
    let server = Stub()
    let phone = Phone(server)
    _ = try await phone.post.openBox(deliverTo: nil)
    phone.clock.now = moment(1, 16, hour)
    _ = try await phone.post.send(
      .timeZone("Europe/London"), to: try box(), pass: pass, notAfter: phone.clock.now + 86400)
    #expect(try left(server).map { $0["held"] as? Bool ?? false } == [true])
  }

  @Test func aNoteDoesNotSayWhichSideOfMidnightItWasSealed() async throws {
    var london = Calendar(identifier: .gregorian)
    london.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
    func at(_ day: Int, _ hour: Int) -> Date {
      london.date(from: DateComponents(year: 2027, month: 1, day: day, hour: hour)) ?? noon
    }
    let server = Stub()
    let phone = Phone(server, clock: Clock(at(10, 12)), calendar: london)
    _ = try await phone.post.openBox(deliverTo: nil)
    for moment in [at(10, 23), at(11, 1)] {
      phone.clock.now = moment
      _ = try await phone.post.send(
        .takeDown, to: try box(), pass: pass, notAfter: moment + 86400)
    }
    let days = try left(server).map { fields in
      let written = try #require(fields["note"] as? String)
      let bytes = try #require(Data(base64Encoded: written))
      return try Sealer(theirs).open(SealedNote(bytes: bytes, shows: false)).runsOut
    }
    #expect(days.count == 2 && Set(days).count == 1)
  }

  /// The server takes a held note that wakes nobody only at a whole hour.
  @Test(arguments: ["America/Toronto", "Asia/Kolkata", "Asia/Kathmandu", "America/St_Johns"])
  func aHeldNoteIsNamedForAWholeHour(zone: String) async throws {
    var there = Calendar(identifier: .gregorian)
    there.timeZone = try #require(TimeZone(identifier: zone))
    let server = Stub()
    let phone = Phone(server, calendar: there)
    _ = try await phone.post.openBox(deliverTo: nil)
    phone.clock.now = try #require(
      there.date(from: DateComponents(year: 2027, month: 1, day: 16, hour: 9)))
    _ = try await phone.post.send(
      .takeDown, to: try box(), pass: pass, notAfter: phone.clock.now + 86400)
    let at = try left(server).map { try #require($0["at"] as? Int) }
    #expect(at.map { $0 % 3600 } == [0])
  }

  /// A late answer must look like one sent at once.
  @Test func anAnswerToALinkGoesTheSameWayByDayAndByNight() async throws {
    let server = Stub()
    let phone = Phone(server)
    _ = try await phone.post.openBox(deliverTo: nil)
    let answer = NoteContent.hello(
      .init(
        box: try box(), pass: pass,
        look: WindowLook(window: .rooftops, shape: .panes, frame: .white),
        timeZone: nil, answering: "AAAAAAAAAAAAAAAAAAAAAA"))
    for hour in [14, 26] {
      phone.clock.now = moment(1, 16, 0) + Double(hour) * 3600
      _ = try await phone.post.send(
        answer, to: try box(), pass: pass, notAfter: phone.clock.now + 86400)
    }
    let held = try left(server).map { $0["held"] as? Bool ?? false }
    #expect(held.count == 2 && Set(held).count == 1)
  }

  /// Every held note goes out at one moment, which is the middle of the night for some readers.
  @Test func nothingHeldMakesASound() async throws {
    let server = Stub()
    let phone = Phone(server)
    _ = try await phone.post.openBox(deliverTo: nil)
    server.always(.offline)
    let gift = NoteContent.gift(
      WindowID(rawValue: "hills"), receipt: Data(repeating: 7, count: 100), again: false)
    _ = try await phone.post.send(gift, to: try box(), pass: pass, notAfter: noon + 7 * 86400)
    server.always(.status(204))
    phone.clock.now = noon + 3600
    try await phone.post.flush()
    let held = try left(server).filter { $0["held"] as? Bool == true }
    #expect(!held.isEmpty)
    #expect(held.allSatisfy { $0["shows"] as? Bool == false })
  }
}
