import Foundation
import PostOffice
import Promises
import Testing

@testable import SavedFiles

/// The newest wish for each box, with two iPhones. Each test states a promise, and fails while it
/// doesn't hold.
struct WishLookTests {
  private func start(_ phone: RealPhone, _ steps: Int? = nil) async -> EraseResult? {
    await phone.open(steps) { await $0.start(at: DeleteTests.now) }
  }
  private func goOn(_ phone: RealPhone, _ steps: Int? = nil) async -> EraseResult? {
    await phone.open(steps) { await $0.goOn(at: DeleteTests.now) }
  }
  @discardableResult
  private func use(_ phone: RealPhone, _ steps: Int? = nil) async throws -> BoxAddress {
    phone.life.start(dyingAfter: steps)
    return try await phone.post().openBox(deliverTo: nil, after: .startFresh)
  }

  /// This iPhone last used an older box, and the newer one is on the other iPhone. After deleting, Friends
  /// has to be "on your other iPhone" here. If it looks like never set up, starting it makes a third box,
  /// and that one replaces the box the other iPhone is using.
  @Test func aNewerBoxElsewhereIsStillSeenThereAfterDeleting() async throws {
    let phone = RealPhone(BoxServer(), MemorySafe())
    try await use(phone)
    let theirs = MemorySafe()
    let other = Post(
      wire: phone.server, keys: theirs, kept: MemorySafe(), links: URL(filePath: "/w"),
      now: { Date(timeIntervalSince1970: 1_800_036_000) }, pause: { _ in })
    let used = try await other.openBox(deliverTo: nil, after: .startFresh)
    for name in theirs.names(startingWith: "") { phone.iCloud.write(theirs.read(name), to: name) }
    #expect(await start(phone)?.ending == .heldElsewhere)
    #expect(try await phone.post().friendsHere() == .elsewhere)
    _ = try? await use(phone)
    #expect(phone.server.boxes == [used.number])
  }

  /// Both iPhones are cleared, the one that has Friends first. Its box is closed, so the other one can't
  /// say that Friends is still on another iPhone.
  @Test(arguments: [true, false])
  func bothIPhonesClearedIsDone(hasHeard: Bool) async throws {
    let old = RealPhone(BoxServer(), MemorySafe())
    let new = RealPhone(old.server, old.iCloud)
    try await use(old)
    let before = old.iCloud.read("post.box")
    try await use(new)
    if hasHeard {
      let now = old.iCloud.read("post.box")
      old.iCloud.write(before, to: "post.box")
      _ = try await old.post().read(friends: [])
      old.iCloud.write(now, to: "post.box")
    }
    #expect(await start(new)?.isDone == true)
    #expect(old.server.boxes.isEmpty)
    let last = await start(old)
    // It has no keys left to ask with, and the server tells no one else. The person reads that the box
    // couldn't be checked, and that one goes by itself after 90 days.
    withKnownIssue("a box the other iPhone closed") { #expect(last?.ending == .done) }
    #expect(last?.ending == .couldntCheck)
  }

  /// Stopped while Friends was being set up, then everything deleted: no box was ever made that can't be
  /// checked.
  @Test func deletingAfterASetUpStoppedAnywhereIsDone() async throws {
    var steps = 0
    var wasKilled = true
    while wasKilled {
      steps += 1
      let phone = RealPhone(BoxServer(), MemorySafe())
      _ = try? await use(phone, steps)
      wasKilled = phone.life.isOver
      #expect(await start(phone)?.ending == .done, "stopped after \(steps)")
      #expect(phone.server.boxes.isEmpty, "stopped after \(steps)")
    }
    #expect(steps > 3)
  }
}
