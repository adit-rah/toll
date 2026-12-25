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
    #expect(result?.ending == (box.isAnothers ? .heldElsewhere : .done))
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
    let last = await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
    #expect(last?.ending == (box.isAnothers ? .heldElsewhere : .done))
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
        let told = await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
        let note: Comment = "\(box), killed after \(first) and \(second.map(String.init) ?? "-")"
        #expect(told?.ending == (box.isAnothers ? .heldElsewhere : nil), note)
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

  /// Friends on another iPhone is closed by its own tap, wherever that's killed, and never by going on
  /// later by itself.
  @Test func theTapTakesOverOrIsAskedForAgain() async throws {
    var steps = 0
    var wasKilled = true
    while wasKilled {
      steps += 1
      let (phone, other, iCloud) = try await phones(.elsewhere)
      let before = contents(iCloud)
      _ = await phone.open(nil) { await $0.start(at: DeleteTests.now) }
      _ = await phone.open(steps) { await $0.closeFromHere(at: DeleteTests.now) }
      wasKilled = phone.life.isOver
      let next = await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
      let note: Comment = "killed after \(steps)"
      if phone.server.boxes.isEmpty {
        #expect(next == nil || next?.isDone == true, note)
        try await check(.here, phone, other, before, note)
      } else {
        #expect(next?.ending == .heldElsewhere, note)
        try await check(.elsewhere, phone, other, before, note)
      }
    }
    #expect(steps > 2)
  }

  /// The list against what's really there: over, waiting, told and untold.
  @Test(arguments: Box.allCases, [true, false])
  func whateverStaysIsOnTheListWithItsReason(_ box: Box, isOnline: Bool) async throws {
    let (phone, _, _) = try await phones(box)
    phone.server.connect(isOnline)
    var result = await phone.open(nil) { await $0.start(at: DeleteTests.now) }
    for _ in 0..<2 {
      let there = phone.there
      #expect(there.contains("iCloudKeychain/" + Self.gift))
      for name in there {
        let saved = Saved.all.first { "\($0.place)/\($0.name.text ?? "-")".isStart(of: name, $0) }
        let its = try #require(saved, "\(name) isn't on the list")
        #expect(its.outlasts != nil, "\(name) has no reason to stay")
        if case .later = its.goes {
          #expect(result?.stays.contains(its) == true, "\(name) isn't told")
        }
      }
      result = await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
    }
  }

  /// Friends set up while an old box is still being closed keeps this iPhone's key to the new one.
  @Test func settingUpWaitsForTheSweep() async throws {
    for turns in 0..<40 {
      let (phone, _, _) = try await phones(.here)
      phone.server.connect(false)
      _ = await phone.open(nil) { await $0.start(at: DeleteTests.now) }
      phone.server.connect(true)
      phone.life.start(dyingAfter: nil)
      let post = phone.post()
      async let closing = BoxAnswer(finishing: post)
      for _ in 0..<turns { await Task.yield() }
      let box = try await post.openBox(deliverTo: nil, after: .startFresh)
      _ = await closing
      #expect(phone.kept.read("post.device") != nil, "after \(turns)")
      #expect(try await post.friendsHere() == .here, "after \(turns)")
      #expect(phone.server.boxes.contains(box.number), "after \(turns)")
    }
  }
}

extension String {
  fileprivate func isStart(of name: String, _ saved: Saved) -> Bool {
    if case .starting = saved.name { name.hasPrefix(self) } else { name == self }
  }
}
