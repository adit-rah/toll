import Foundation
import PostOffice
import Promises
import Testing

@testable import SavedFiles

/// What's said and done about a box after everything is deleted, when another iPhone has a part in it.
/// Each test states a promise, and fails while it doesn't hold, but for those marked held.
struct EndingLookTests {
  private static let pass = WritePass(secret: "a friend's")
  private let phone = RealPhone(BoxServer(), MemorySafe())

  /// Their other iPhone, an hour later, with a Keychain that iCloud hasn't brought together yet.
  private func other(_ keys: MemorySafe) -> Post {
    Post(
      wire: phone.server, keys: keys, kept: MemorySafe(), links: URL(filePath: "/w"),
      now: { Date(timeIntervalSince1970: 1_800_036_000) }, pause: { _ in })
  }

  private func bring(_ from: MemorySafe, to other: MemorySafe) {
    for name in from.names(startingWith: "") { other.write(from.read(name), to: name) }
  }

  private func setUp() async throws -> BoxAddress {
    let box = try await phone.post().openBox(deliverTo: Data([1]), after: .startFresh)
    try await phone.post().allow(Self.pass)
    return box
  }

  private func iCloudIsOff() {
    for name in phone.iCloud.names(startingWith: "") { phone.iCloud.write(nil, to: name) }
  }

  private func start() async -> EraseResult? {
    await phone.open(nil) { await $0.start(at: DeleteTests.now) }
  }
  private func goOn() async -> EraseResult? {
    await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
  }

  // MARK: never "done" while it's open

  /// This iPhone knows that another one holds the box, and has no keys to ask with.
  @Test func aBoxKnownToBeElsewhereIsToldWithoutItsKeys() async throws {
    _ = try await setUp()
    let before = phone.iCloud.read("post.box")
    _ = try await other(phone.iCloud).openBox(deliverTo: nil, after: .startFresh)
    // It heard from the server, ahead of iCloud.
    phone.iCloud.write(before, to: "post.box")
    phone.life.start(dyingAfter: nil)
    _ = try await phone.post().read(friends: [])
    iCloudIsOff()
    let result = await start()
    #expect(!phone.server.boxes.isEmpty)
    #expect(result?.isDone == false)
  }

  /// A new iPhone, where iCloud has brought a friend and not the keys.
  @Test func aFriendWithoutTheKeysIsNotDone() async throws {
    _ = try await setUp()
    phone.kept.write(nil, to: "post.device")
    for name in phone.iCloud.names(startingWith: "") where !name.hasPrefix("post.friend.") {
      phone.iCloud.write(nil, to: name)
    }
    #expect(await start()?.isDone == false)
  }

  /// Deleted without internet, then moved a newer box of theirs here. The old one is never closed.
  @Test func aBoxLeftBehindBySettingUpAgainIsTold() async throws {
    let old = try await setUp()
    phone.server.connect(false)
    #expect(await start()?.ending == .stillGoing)
    phone.server.connect(true)
    let fresh = MemorySafe()
    _ = try await other(fresh).openBox(deliverTo: nil, after: .startFresh)
    bring(fresh, to: phone.iCloud)
    phone.life.start(dyingAfter: nil)
    _ = try await phone.post().openBox(deliverTo: nil, after: .startFresh)
    let result = await goOn()
    let isOpen = phone.server.boxes.contains(old.number)
    #expect(!isOpen || result?.isDone == false)
  }

  /// iPhone may start the app before it's first unlocked, when the Keychain can't be read. `hasFriends`
  /// then says yes, as the app has it, and what still had to be told is forgotten.
  @Test func aLaunchBeforeTheFirstUnlockForgetsNothing() async throws {
    _ = try await setUp()
    _ = try await other(phone.iCloud).openBox(deliverTo: nil, after: .startFresh)
    #expect(await start()?.ending == .heldElsewhere)
    let locked = LockedPhone(phone: phone)
    let delete = try #require(
      DeleteEverything(phone: locked, shared: DeleteTests.shared, disk: phone.disk))
    _ = await delete.goOn(at: DeleteTests.now)
    #expect(await goOn()?.ending == .heldElsewhere)
  }

  // MARK: held

  /// Killed at every step without the keys, it's never called done, and is closed when they come.
  @Test func withoutTheKeysKilledAnywhere() async throws {
    var first = 0
    var wasKilled = true
    while wasKilled {
      first += 1
      let phone = RealPhone(BoxServer(), MemorySafe())
      _ = try await phone.post().openBox(deliverTo: Data([1]), after: .startFresh)
      try await phone.post().allow(Self.pass)
      let cloud = MemorySafe()
      for name in phone.iCloud.names(startingWith: "") {
        cloud.write(phone.iCloud.read(name), to: name)
        phone.iCloud.write(nil, to: name)
      }
      _ = await phone.open(first) { await $0.start(at: DeleteTests.now) }
      wasKilled = phone.life.isOver
      let next = await phone.open(nil) { await $0.goOn(at: DeleteTests.now) }
      #expect(next?.ending == .couldntCheck, "killed after \(first)")
      _ = await phone.open(1) { delete in
        delete.understood()
        return nil
      }
      for name in cloud.names(startingWith: "") { phone.iCloud.write(cloud.read(name), to: name) }
      for _ in 0..<2 { _ = await phone.open(nil) { await $0.goOn(at: DeleteTests.now) } }
      #expect(phone.server.boxes.isEmpty, "killed after \(first)")
      #expect(phone.iCloud.names(startingWith: "").isEmpty, "killed after \(first)")
      #expect(phone.kept.names(startingWith: "").isEmpty, "killed after \(first)")
    }
    #expect(first > 3)
  }
}

/// `RealPhone` with a Keychain nobody can read yet.
private struct LockedPhone: ErasingPhone {
  private struct Shut: Safe {
    struct Locked: Error {}
    func read(_ name: String) throws -> Data? { throw Locked() }
    func write(_ data: Data?, to name: String) throws { throw Locked() }
    func names(startingWith prefix: String) throws -> [String] { throw Locked() }
  }
  let phone: RealPhone
  private var post: Post {
    Post(wire: phone.server, keys: Shut(), kept: Shut(), links: URL(filePath: "/w"))
  }
  func erase(_ what: Erased) async -> Bool { false }
  func lookAgain() async -> Set<Erased> { [] }
  func boxes() async -> Set<String>? { try? await post.boxesSeen() }
  func close(_ boxes: Set<String>) async -> [String: BoxAnswer] {
    await post.close(boxes).mapValues(BoxAnswer.init)
  }
  func goOnClosing(_ boxes: Set<String>) async -> [String: BoxAnswer] {
    await post.goOnClosing(boxes).mapValues(BoxAnswer.init)
  }
  func letGo() async -> Bool { await post.letGo() }
}
