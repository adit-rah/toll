import Foundation
import PostOffice
import Promises
import Testing

@testable import SavedFiles

/// "Delete everything" with the real post office, on an iPhone whose Friends is here or on another one.
struct BoxTests {
  enum Box: CaseIterable {
    case here
    /// Another iPhone took it, and iCloud has said so.
    case elsewhere
    /// The same, and iCloud hasn't.
    case elsewhereUntold
    /// The server erased it by itself.
    case gone
    /// The same, after another iPhone took it.
    case goneElsewhere

    var isAnothers: Bool { self == .elsewhere || self == .elsewhereUntold }
  }

  private static let pass = WritePass(secret: "a friend's")
  private static let gift = "window-gift.hills"

  /// The phone that deletes, the other one, and what the box had in iCloud before.
  private func phones(_ box: Box) async throws -> (RealPhone, RealPhone, MemorySafe) {
    let (server, iCloud) = (BoxServer(), MemorySafe())
    let phone = RealPhone(server, iCloud)
    let other = RealPhone(server, iCloud)
    _ = try await phone.post().openBox(deliverTo: Data([1]), after: .startFresh)
    try await phone.post().allow(Self.pass)
    let before = iCloud.read("post.box")
    if box != .here, box != .gone {
      _ = try await other.post().openBox(deliverTo: Data([2]), after: .startFresh)
    }
    if box == .elsewhereUntold { iCloud.write(before, to: "post.box") }
    if box == .gone || box == .goneElsewhere { server.eraseOld() }
    iCloud.write(Data("receipt".utf8), to: Self.gift)
    return (phone, other, iCloud)
  }

  private func contents(_ safe: MemorySafe) -> [String: Data] {
    Dictionary(
      uniqueKeysWithValues: safe.names(startingWith: "").compactMap { name in
        safe.read(name).map { (name, $0) }
      })
  }

  /// The same end, however it got there.
  private func check(
    _ box: Box, _ phone: RealPhone, _ other: RealPhone, _ before: [String: Data], _ note: Comment
  ) async throws {
    let after = contents(phone.iCloud)
    #expect(after[Self.gift] == before[Self.gift], note)
    #expect(contents(phone.kept).isEmpty, note)
    #expect(phone.disk.files["/shared/erasing.json"] == nil, note)
    guard box.isAnothers else {
      #expect(after.keys.sorted() == [Self.gift] && phone.server.boxes.isEmpty, note)
      return
    }
    #expect(after == before, note)
    // The other iPhone goes on as if nothing had happened.
    #expect(phone.server.boxes.count == 1, note)
    if box == .elsewhereUntold {
      _ = try await other.post().openBox(deliverTo: Data([2]), after: .startFresh)
    }
    #expect(try await other.post().friendsHere() == .here, note)
    #expect(try await !other.post().isCancelled(Self.pass), note)
    try await other.post().allow(WritePass(secret: "another friend's"))
  }

  @Test(arguments: Box.allCases)
  func onlyAClosedBoxLeavesICloud(_ box: Box) async throws {
    let (phone, other, iCloud) = try await phones(box)
    let before = contents(iCloud)
    let result = await phone.open(nil) { await $0.start(at: DeleteTests.now) }
    #expect(result?.isDone == true)
    try await check(box, phone, other, before, "\(box)")
  }

  /// Nobody knows who holds it, so all of it stays and nothing of anyone's is lost.
  @Test(arguments: Box.allCases)
  func offlineItWaitsForTheAnswer(_ box: Box) async throws {
    let (phone, other, iCloud) = try await phones(box)
    let before = contents(iCloud)
    phone.server.connect(false)
    let result = await phone.open(nil) { await $0.start(at: DeleteTests.now) }
    #expect(result?.left == [.box] && result?.canStartAgain == true)
    for days in [1.0, 400] {
      let later = DeleteTests.now + days * 86_400
      #expect(await phone.open(nil) { await $0.goOn(at: later) }?.left == [.box])
    }
    #expect(contents(iCloud).filter { before[$0.key] != nil } == before)
    #expect(phone.kept.names(startingWith: "") == ["post.device"])
    phone.server.connect(true)
    #expect(await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }?.isDone == true)
    try await check(box, phone, other, before, "\(box)")
  }

  /// Killed at any step, asking or answered, and once more on the way back.
  @Test(arguments: Box.allCases, [true, false])
  func killedAnywhereItEndsTheSame(_ box: Box, isOnline: Bool) async throws {
    var first = 0
    var wasKilled = true
    while wasKilled {
      first += 1
      for second in [nil, 1 + first * 5 % 13] {
        let (phone, other, iCloud) = try await phones(box)
        let before = contents(iCloud)
        phone.server.connect(isOnline)
        _ = await phone.open(first) { await $0.start(at: DeleteTests.now) }
        wasKilled = phone.life.isOver
        _ = await phone.open(second) { await $0.goOn(at: DeleteTests.now) }
        phone.server.connect(true)
        _ = await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
        #expect(await phone.open(nil) { await $0.goOn(at: DeleteTests.now) } == nil)
        let note: Comment = "\(box), killed after \(first) and \(second.map(String.init) ?? "-")"
        try await check(box, phone, other, before, note)
      }
    }
    #expect(first > 3)
  }

  /// Someone starts Friends again here before the old box is closed. The new one is left alone.
  @Test func aNewBoxKeepsItsKeys() async throws {
    let (phone, _, iCloud) = try await phones(.here)
    phone.server.connect(false)
    _ = await phone.open(nil) { await $0.start(at: DeleteTests.now) }
    phone.server.connect(true)
    let old = phone.server.boxes
    let new = try await phone.post().openBox(deliverTo: nil, after: .startFresh)
    try await phone.post().allow(Self.pass)
    let device = phone.kept.read("post.device")
    #expect(await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }?.isDone == true)
    #expect(phone.server.boxes == [new.number] && !old.contains(new.number))
    #expect(iCloud.names(startingWith: "post.keys.") == ["post.keys." + new.number])
    #expect(device != nil && phone.kept.read("post.device") == device)
    #expect(try await phone.post().friendsHere() == .here)
  }
}
