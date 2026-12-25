import Foundation
import PostOffice
import Promises
import Synchronization
import Testing

@testable import SavedFiles

/// The real post office, with nothing left in the Keychain but what deleting keeps.
struct BoxTests {
  private final class Server: Wire {
    struct Offline: Error {}
    let state = Mutex((isOnline: true, asked: [String]()))

    func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
      let isOnline = state.withLock { state in
        if state.isOnline { state.asked.append(path) }
        return state.isOnline
      }
      guard isOnline else { throw Offline() }
      return path == "/collect"
        ? Answer(status: 200, body: Data(#"{"notes":[]}"#.utf8)) : Answer(status: 204, body: Data())
    }
  }

  /// Or forgotten, when the internet never came back and the server has erased it by itself.
  @Test(arguments: [true, false])
  func aBoxDeletedOfflineIsClosedLater(isBackOnline: Bool) async throws {
    let server = Server()
    let (keys, kept) = (MemorySafe(), MemorySafe())
    let links = try #require(URL(string: "https://example.invalid/w"))
    let now = Date(timeIntervalSince1970: 1_800_032_400)
    func post() -> Post {
      Post(wire: server, keys: keys, kept: kept, links: links, now: { now }, pause: { _ in })
    }
    let before = post()
    _ = try await before.openBox(deliverTo: nil, after: .startFresh)
    server.state.withLock { $0 = (false, []) }
    await #expect(throws: PostError.self) { try await before.closeBox() }

    for safe in [keys, kept] {
      for name in safe.names(startingWith: "") {
        #expect(Saved.friends.contains { $0.name.covers(name) }, "\(name) isn't on the list")
        if !Saved.closesBox(service: Saved.postService, account: name) {
          safe.write(nil, to: name)
        }
      }
    }
    #expect(await !post().finishClosingBox())
    if isBackOnline {
      server.state.withLock { $0.isOnline = true }
      #expect(await post().finishClosingBox())
    } else {
      #expect(await post().forgetClosingBox())
    }
    #expect(server.state.withLock { $0.asked } == (isBackOnline ? ["/close"] : []))
    #expect(keys.names(startingWith: "post.keys.").isEmpty && keys.read("post.box") == nil)

    // Then nothing of the old box has a reason to stay, unless a new one uses it.
    let names = (keys.names(startingWith: "") + kept.names(startingWith: "")).sorted()
    #expect(!names.isEmpty && Saved.leftOfAClosedBox(names) == names)
    #expect(Saved.leftOfAClosedBox(names + ["post.box"]).isEmpty)
    #expect(Saved.leftOfAClosedBox(names + ["post.keys.2"]).isEmpty)
  }
}
