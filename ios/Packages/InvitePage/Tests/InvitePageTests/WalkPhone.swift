import Foundation
import Friends
import FriendsPages
import InvitePages
import Pages
import PostOffice
import Promises
import StandIns
import Synchronization
import Testing

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// The server's own code on this machine, as `PostOffice`'s tests find it.
let localServer = ProcessInfo.processInfo.environment["POST_OFFICE_URL"].flatMap(
  URL.init(string:))

/// The internet of one phone, which can be taken away.
final class FlakyWire: Wire {
  private let real: URLSessionWire
  let isLost = Mutex(false)
  init(_ base: URL) { real = URLSessionWire(base: base, patience: 600) }
  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    if isLost.withLock({ $0 }) { throw URLError(.notConnectedToInternet) }
    return try await real.post(path, body: body, signature: signature)
  }
}

final class MemoryCircle: CircleStore {
  private let kept = Mutex<Circle?>(nil)
  func read() -> StoredCircle { kept.withLock { $0 }.map(StoredCircle.circle) ?? .nothing }
  func write(_ circle: Circle) -> Bool {
    kept.withLock { $0 = circle }
    return true
  }
}

/// iCloud has nothing to bring someone new, and the test doesn't wait a minute to learn it.
let nothingInICloud: @Sendable () async throws -> ICloudWait = {
  try await ICloudWait(arrived: { false }, pause: { _ in })
}

/// As the app makes one: 32 random bytes, written for a web address. The real post office's sealing
/// refuses anything else.
private let newPass: @Sendable () -> WritePass = {
  let secret = Data((0..<32).map { _ in UInt8.random(in: .min ... .max) }).base64EncodedString()
  return WritePass(
    secret: secret.replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: ""))
}

/// A person at an iPhone, who presses only what a page shows.
final class Walker {
  let desk: FriendsDesk
  var now: Date
  private let calendar: Calendar
  private(set) var page = PageID.friends
  private var state = Invite.start(
    .invite, Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20)))
  private var list = FriendPages.start(
    .friends, Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20)))
  private(set) var shared: URL?

  init(
    _ letters: any LettersPart, now: Date, calendar: Calendar,
    wait: (@Sendable () async throws -> ICloudWait)? = nothingInICloud
  ) {
    self.now = now
    self.calendar = calendar
    desk = FriendsDesk(
      store: MemoryCircle(), letters: letters, calendar: { calendar },
      newPass: newPass, wait: wait)
  }

  private var snapshot: Snapshot {
    var snapshot = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    snapshot.now = now
    snapshot.calendar = calendar
    snapshot.friendsNow = desk.now(at: now)
    return snapshot
  }

  var shows: Page {
    page == .friends ? FriendPages.page(page, list, snapshot) : Invite.page(page, state, snapshot)
  }
  var title: String { shows.title?.text ?? "" }

  func press(_ label: String) async throws {
    let page = shows
    let buttons = [page.main, page.corner].compactMap(\.self) + page.others
    let button = try #require(
      buttons.first { $0.label.text == label && $0.enabled }, "no “\(label)” on “\(title)”")
    await carryOut(tap(.tap(button.id)))
  }

  func type(_ text: String) async throws {
    let fields = shows.parts.filter { if case .field = $0 { true } else { false } }
    try #require(!fields.isEmpty, "no field on “\(title)”")
    await carryOut(tap(.type("name", text)))
  }

  private func tap(_ input: PageInput) -> [PageStep] {
    page == .friends
      ? FriendPages.tap(input, on: page, &list, snapshot)
      : Invite.tap(input, on: page, &state, snapshot)
  }

  private func carryOut(_ steps: [PageStep]) async {
    for step in steps {
      switch step {
      case .send(.friends(let command)): _ = await desk.send(command, at: now)
      case .go(let next): page = next
      case .back, .close: page = .friends
      case .share(.invitation(let link)): shared = link
      default: Issue.record("unexpected \(step)")
      }
    }
  }

  /// What the app does with a tapped link.
  func open(_ link: URL) async {
    _ = await desk.send(.openLink(link), at: now)
    page = .joining
  }

  /// The app is brought to the front, on the Friends tab.
  func look() async {
    await desk.lookAgain(at: now)
    page = .friends
    page = shows.over ?? .friends
  }

  func writeGoodnight() async {
    guard let friend = desk.now(at: now).friends.first else { return }
    _ = await desk.send(.send(.goodnight, to: friend.id), at: now)
  }

  var tiles: [String] {
    shows.parts.flatMap { part -> [String] in
      guard case .friendWindows(let tiles) = part else { return [] }
      return tiles.map(\.name.text)
    }
  }
}
