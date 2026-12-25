import Foundation
import PostOffice
import Promises
import Synchronization

@testable import SavedFiles

/// The server's rules for who holds a box and what's closed.
final class BoxServer: Wire {
  struct Offline: Error {}
  private struct Asked: Decodable {
    var box: String
    var holder: String?
    var take: Bool?
    var passes: [String]?
  }
  private struct Box: Encodable {
    var holder: String?
    var passes: [String] = []
    var version = 0
    var notes: [Data] = []
  }
  private let state = Mutex((isOnline: true, boxes: [String: Box](), closed: Set<String>()))

  func connect(_ isOnline: Bool) { state.withLock { $0.isOnline = isOnline } }
  /// Nobody opened them for too long.
  func eraseOld() { state.withLock { $0.boxes = [:] } }
  var boxes: Set<String> { state.withLock { Set($0.boxes.keys) } }

  /// What the server says: the status, and in the body the word and the box asked about.
  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    let asked = try JSONDecoder().decode(Asked.self, from: body)
    let answer = try short(path, asked)
    var said = (try? JSONSerialization.jsonObject(with: answer.body)) as? [String: Any] ?? [:]
    said["box"] = asked.box
    said["word"] =
      switch answer.status {
      case 409: "moved"
      case 410: "closed"
      case 404: "gone"
      default: path == "/close" ? "closed" : "ok"
      }
    return Answer(
      status: answer.status == 204 ? 200 : answer.status,
      body: try JSONSerialization.data(withJSONObject: said))
  }

  private func short(_ path: String, _ asked: Asked) throws -> Answer {
    try state.withLock { state in
      guard state.isOnline else { throw Offline() }
      let box = state.boxes[asked.box]
      if let box, box.holder != asked.holder, asked.take != true {
        return Answer(status: 409, body: Data(#"{"error":"elsewhere"}"#.utf8))
      }
      if path == "/close" {
        state.boxes[asked.box] = nil
        state.closed.insert(asked.box)
        return Answer(status: 204, body: Data())
      }
      if state.closed.contains(asked.box) {
        return Answer(status: 410, body: Data(#"{"error":"closed"}"#.utf8))
      }
      guard path == "/open" || box != nil else {
        return Answer(status: 404, body: Data(#"{"error":"boxGone"}"#.utf8))
      }
      var new = box ?? Box()
      new.holder = asked.holder
      if path == "/open", asked.take != true {
        new.passes = asked.passes ?? []
        new.version += 1
      }
      state.boxes[asked.box] = new
      return path == "/open" && asked.take != true
        ? Answer(status: 204, body: Data())
        : Answer(status: 200, body: try JSONEncoder().encode(new))
    }
  }
}

/// The phone dies before this many steps are done, wherever they're taken.
final class Life: Sendable {
  struct Dead: Error {}
  private let left = Mutex(Int?.none)
  private let disk: PretendDisk

  init(_ disk: PretendDisk) { self.disk = disk }

  func start(dyingAfter steps: Int?) {
    disk.set(.none)
    left.withLock { $0 = steps }
  }
  var isOver: Bool { left.withLock { $0 == 0 } || disk.look(at: URL(filePath: "/none")) == .shut }

  func step() throws {
    if isOver { throw Dead() }
    let isLast = left.withLock { left in
      left = left.map { $0 - 1 }
      return left == 0
    }
    if isLast { disk.stop() }
  }
}

/// An iPhone with the real post office, and a Keychain its other iPhones share the synced half of.
struct RealPhone: ErasingPhone {
  let server: BoxServer
  let iCloud: MemorySafe
  let kept = MemorySafe()
  let disk: PretendDisk
  let life: Life

  init(_ server: BoxServer, _ iCloud: MemorySafe) {
    self.server = server
    self.iCloud = iCloud
    disk = DeleteTests.full()
    life = Life(disk)
  }

  private struct Mortal: Safe, Wire {
    let safe: MemorySafe
    let server: BoxServer
    let life: Life

    func read(_ name: String) throws -> Data? {
      if life.isOver { throw Life.Dead() }
      return safe.read(name)
    }
    func write(_ data: Data?, to name: String) throws {
      try life.step()
      safe.write(data, to: name)
    }
    func names(startingWith prefix: String) throws -> [String] {
      if life.isOver { throw Life.Dead() }
      return safe.names(startingWith: prefix)
    }
    /// The server can have heard it, and the phone not the answer.
    func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
      if life.isOver { throw Life.Dead() }
      let answer = try await server.post(path, body: body, signature: signature)
      try life.step()
      return answer
    }
  }

  /// All there is, as the list writes it.
  var there: [String] {
    disk.files.keys.map {
      $0.replacingOccurrences(of: "/shared/kept/", with: "kept/")
        .replacingOccurrences(of: "/shared/", with: "shared/")
        .replacingOccurrences(of: "/own/", with: "own/")
    } + iCloud.names(startingWith: "").map { "iCloudKeychain/" + $0 }
      + kept.names(startingWith: "").map { "keychain/" + $0 }
  }

  /// A new one each time the app opens.
  func post() -> Post {
    Post(
      wire: Mortal(safe: kept, server: server, life: life),
      keys: Mortal(safe: iCloud, server: server, life: life),
      kept: Mortal(safe: kept, server: server, life: life),
      links: URL(filePath: "/w"), now: { Date(timeIntervalSince1970: 1_800_032_400) },
      pause: { _ in })
  }

  func open(_ steps: Int?, _ body: (DeleteEverything) async -> EraseResult?) async -> EraseResult? {
    life.start(dyingAfter: steps)
    guard let delete = DeleteEverything(phone: self, shared: DeleteTests.shared, disk: disk) else {
      return nil
    }
    return await body(delete)
  }

  /// As the Keychain does it, by the same rules.
  private func sweep(_ goes: ([KeychainName]) -> Set<KeychainName>) -> Bool {
    func name(_ account: String, _ isSynced: Bool) -> KeychainName {
      KeychainName(
        service: account.hasPrefix("window-gift.") ? Saved.giftService : Saved.postService,
        account: account, isSynced: isSynced)
    }
    let all =
      iCloud.names(startingWith: "").map { name($0, true) }
      + kept.names(startingWith: "").map { name($0, false) }
    for item in goes(all).sorted(by: { ($0.account ?? "") < ($1.account ?? "") }) {
      guard (try? life.step()) != nil, let account = item.account else { return false }
      (item.isSynced ? iCloud : kept).write(nil, to: account)
    }
    return !life.isOver
  }

  func erase(_ what: Erased, keepingBox: Bool) async -> Bool {
    switch what {
    case .files: DeleteTests.folders.erase(disk: disk)
    case .keychain: sweep { Saved.goes(from: $0, keepingBox: keepingBox) }
    default: !life.isOver
    }
  }

  func lookAgain(keepingBox: Bool) async -> Set<Erased> {
    var left: Set<Erased> = []
    for what in [Erased.files, .keychain] where await !erase(what, keepingBox: keepingBox) {
      left.insert(what)
    }
    return left
  }

  func closeBox(takingOver: Bool) async -> BoxAnswer {
    forgetting(await BoxAnswer(closing: post(), takingOver: takingOver))
  }

  func finishClosingBox() async -> BoxAnswer {
    forgetting(await BoxAnswer(finishing: post()))
  }

  func hasFriends() async -> Bool { (try? await post().friendsHere()) == .here }

  private func forgetting(_ answer: BoxAnswer) -> BoxAnswer {
    if answer.isKnown { _ = sweep { Saved.goesOnceClosed(from: $0) } }
    return answer
  }
}

// As `Next` has it, which only builds for an iPhone.
extension BoxAnswer {
  init(closing post: Post, takingOver: Bool) async {
    do throws(PostError) {
      try await post.closeBox(takingOver: takingOver)
      self = .closed
    } catch {
      self =
        switch error {
        case .movedAway: .elsewhere
        case .looking: .noKeys
        default: .waiting
        }
    }
  }

  init(finishing post: Post) async {
    self =
      switch await post.goOnClosingBox() {
      case .closed:
        // Stopped after the answer and before it was written down, it's still to be told.
        (try? await post.friendsHere()) == .elsewhere ? .elsewhere : .closed
      case .elsewhere: .elsewhere
      case .waiting: .waiting
      case .noKeys: .noKeys
      }
  }
}
