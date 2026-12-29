import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// Whatever a friend's phone writes, well made or made up, reading it sends nothing to anyone.
struct SilentReadingTests {
  /// Every kind of note there is. `i` turns the made-up parts over.
  private func notes(
    _ i: Int, _ box: BoxAddress, _ pass: WritePass, link: String, now: Date
  ) -> [NoteContent] {
    let tonight = Night(containing: now, in: calendar())
    let night = i.isMultiple(of: 3) ? tonight.adding(i % 7 - 3, in: calendar()) : tonight
    let soon = now.addingTimeInterval(Double(i % 5 - 1) * 1800)
    let receipt = Data("made up \(i % 4)".utf8)
    let other = BoxAddress(number: "nobody \(i)", publicKey: Data(repeating: UInt8(i), count: 32))
    let window = i.isMultiple(of: 2) ? WindowID.openSea : WindowID(rawValue: "none-\(i)")
    func hello(_ box: BoxAddress, _ answering: String?) -> NoteContent {
      .hello(
        .init(box: box, pass: pass, look: sea, timeZone: "Europe/London", answering: answering))
    }
    return Note.allCases.map { .said($0, night: night) } + [
      hello(box, nil), hello(box, "made up \(i)"), hello(box, link), hello(other, link),
      .turnInAsk(at: soon, night: night),
      .turnInAnswer(yes: true, at: soon, night: night),
      .turnInAnswer(yes: false, at: soon, night: night),
      .lend(window, night: night),
      .gift(window, receipt: receipt, again: false),
      .gift(window, receipt: receipt, again: true),
      .gotGift(Circle.mark(Data([7]))),
      .gotGift(receipt),
      .window(i.isMultiple(of: 2) ? sea : rooftops),
      .timeZone(i.isMultiple(of: 2) ? nil : "Nowhere/\(i)"),
      .goesOutAt(nil),
    ]
  }

  @Test func aHundredReadingsOfEverythingSendNothing() async throws {
    let two = try await Pair()
    let sam = try two.ada.friend().id
    // Things of Ada's that are waiting: a gift not known to have come, a note with no way out, a
    // changed window, and a link nobody has answered.
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: sam)))
    await two.office.goDown()
    #expect(await two.ada.tap(.send(.bigDay, to: sam)))
    #expect(await two.ada.tap(.setLook(sea)))
    await two.office.goDown(false)
    guard case .link(let url) = await two.ada.desk.invite("Noor", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    let link = try #require(two.ada.letters.invitation(from: url))
    let ada = try #require(two.sam.circle.people.first)
    let from = try #require(two.sam.circle.box)
    let sent = two.ada.letters.sent.count

    var time = at(10, 13)
    for i in 0..<100 {
      // Round the clock, through several weeks.
      time += 7 * 3600 + 11 * 60
      two.clock.now = time
      var written = notes(i, from, ada.myPass, link: link.answer, now: time)
      if i == 99 { written.append(.takeDown) }
      for content in written {
        _ = try await two.sam.letters.send(
          content, to: ada.box, pass: ada.theirPass, notAfter: time + 86400)
      }
      await two.ada.look()
      // And the app stopped and opened again, now and then.
      if i.isMultiple(of: 9) { two.ada.restart() }
      await two.ada.look()
      #expect(two.ada.letters.sent.count == sent, "\(i)")
    }
  }
}
