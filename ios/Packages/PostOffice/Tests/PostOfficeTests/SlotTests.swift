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
}
