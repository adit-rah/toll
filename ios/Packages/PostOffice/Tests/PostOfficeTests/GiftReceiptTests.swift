import Foundation
import Promises
import Testing

@testable import PostOffice
@testable import Sealing

/// A gift's receipt says when its giver was awake and paid. The post office holds it only on the way.
private let receipt = Data(
  String(repeating: #"{"purchaseDate":1799640180000,"mark":"AbCdEfGh"}"#, count: 100).utf8)
private let gift = NoteContent.gift(
  WindowID(rawValue: "lake"), receipt: receipt, again: false)

/// Any of it that's there, plain or as base64 once or twice over.
private func traces(in data: Data) -> Bool {
  let text = String(decoding: data, as: UTF8.self)
  let once = receipt.base64EncodedString()
  let twice = Data(once.utf8).base64EncodedString()
  return ["1799640180000", "AbCdEfGh", String(once.prefix(24)), String(twice.prefix(24))]
    .contains { text.contains($0) }
}

private func everything(_ safe: MemorySafe) -> Data {
  safe.names(startingWith: "").reduce(into: Data()) { $0.append(safe.read($1) ?? Data()) }
}

@Test func theSendersPhoneKeepsNoneOfItOnceItHasLeft() async throws {
  let server = Stub()
  let phone = Phone(server)
  _ = try await phone.post.openBox(deliverTo: nil)
  let sam = PhoneKeys()
  let box = BoxAddress(number: somebody.number, publicKey: try sam.publicKey())
  server.always(.offline)
  _ = try await phone.post.send(gift, to: box, pass: pass, notAfter: noon + 86400)
  // While it waits to go it has to be there, or this looks for nothing.
  #expect(traces(in: everything(phone.kept)))
  server.always(.status(204))
  try await phone.post.retryAll()
  #expect(!traces(in: everything(phone.kept)))
  #expect(!traces(in: everything(phone.keys)))
}

@Test func theFriendsPostOfficeKeepsNoneOfItOnceItIsTaken() throws {
  let ada = PhoneKeys()
  let sam = PhoneKeys()
  let notes = try Sealer(ada).seal(gift, to: try sam.publicKey(), at: noon)
  #expect(notes.count > 1)
  var inbox = Inbox()
  var taken: Received?
  for note in notes {
    let opened = try Sealer(sam).open(note)
    taken = inbox.take(opened, friends: [opened.sender], at: noon) ?? taken
  }
  let received = try #require(taken)
  #expect(traces(in: try JSONEncoder().encode(inbox)))
  inbox.done([received.id])
  #expect(!traces(in: try JSONEncoder().encode(inbox)))
}
