import Foundation
import PostOffice
import Promises
import Testing

@testable import SavedFiles

/// What someone is told once everything is deleted, when the box in iCloud is still open. Each test
/// states a promise, and fails while it doesn't hold.
struct SharedKeysTests {
  private func phone() async throws -> (RealPhone, BoxAddress) {
    let phone = RealPhone(BoxServer(), MemorySafe())
    let box = try await phone.post().openBox(deliverTo: Data([1]), after: .startFresh)
    try await phone.post().allow(WritePass(secret: "a friend's"))
    return (phone, box)
  }

  private func start(_ phone: RealPhone) async -> EraseResult? {
    await phone.open(nil) { await $0.start(at: DeleteTests.now) }
  }

  /// Friends still see the box, and its keys are in this person's iCloud. Someone whose other iPhone is
  /// sold or broken has no other way to know.
  @Test(arguments: [true, false])
  func aBoxLeftOpenIsTold(hasOther: Bool) async throws {
    let (phone, box) = try await phone()
    if hasOther {
      _ = try await RealPhone(phone.server, phone.iCloud).post()
        .openBox(deliverTo: Data([2]), after: .startFresh)
    } else {
      // Moved to a new iPhone, which hasn't the old one's own key.
      phone.kept.write(nil, to: "post.device")
    }
    let result = await start(phone)
    #expect(phone.server.boxes == [box.number])
    #expect(result?.stays.isEmpty == false)
  }

  /// iCloud hasn't brought the keys yet, or was turned off while the box waited to be closed.
  @Test(arguments: [true, false])
  func withoutTheKeysItIsNotCalledDone(isWaiting: Bool) async throws {
    let (phone, _) = try await phone()
    if isWaiting {
      phone.server.connect(false)
      #expect(await start(phone)?.left == [.box])
      phone.server.connect(true)
    }
    for name in phone.iCloud.names(startingWith: "") { phone.iCloud.write(nil, to: name) }
    let result =
      isWaiting
      ? await phone.open(nil) { await $0.goOn(at: DeleteTests.now) } : await start(phone)
    #expect(!phone.server.boxes.isEmpty)
    #expect(result?.isDone == false)
  }

  /// "Nil for all that goes": whatever is there after everything is deleted has its reason.
  @Test func allThatStaysHasAReason() async throws {
    let (phone, _) = try await phone()
    #expect(await start(phone)?.isDone == true)
    #expect(await phone.open(nil) { await $0.goOn(at: DeleteTests.now) } == nil)
    for path in phone.disk.files.keys {
      let name = URL(filePath: path).lastPathComponent
      #expect(Saved.owner(ofFileNamed: name, in: .shared)?.outlasts != nil, "\(name)")
    }
  }
}
