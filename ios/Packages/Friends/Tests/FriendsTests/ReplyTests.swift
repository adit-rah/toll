import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// Reading a note sends nothing back at once.
struct ReplyTests {
  @Test func readingAGiftSendsNothingBackAtOnce() async throws {
    let two = try await Pair()
    let sam = try two.ada.friend().id
    #expect(await two.ada.tap(.give(.openSea, receipt: Data("made up".utf8), to: sam)))
    two.clock.now = at(11, 5, 5)
    await two.sam.look()
    #expect(two.sam.letters.sent.filter { $0.at == two.clock.now }.map(\.content) == [])
  }

  @Test func readingASecondAnswerToALinkSendsNothingBackAtOnce() async throws {
    let two = try await Pair()
    let ada = try #require(two.sam.circle.people.first)
    let hello = NoteContent.hello(
      .init(
        box: try #require(two.sam.circle.box), pass: ada.myPass, look: sea,
        timeZone: "America/Toronto", answering: "AAAAAAAAAAAAAAAAAAAAAA"))
    _ = try await two.sam.letters.send(
      hello, to: ada.box, pass: ada.theirPass, notAfter: at(12, 12))
    two.clock.now = at(11, 5, 5)
    await two.ada.look()
    #expect(two.ada.letters.sent.filter { $0.at == two.clock.now }.map(\.content) == [])
  }
}
