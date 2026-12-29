import Foundation
import Promises

/// What a person has just tapped to send, and to whom. Only their own command makes one. Without one,
/// nothing goes but what was tapped before, didn't get there and may be held for a fixed hour. So a
/// note's arrival says no more than a tap, or which noon or evening.
struct Tap: Sendable {
  let to: Set<BoxAddress>

  /// Nil for a command that sends nothing. `answering` is whose link was just answered. A changed
  /// window is for everyone.
  init?(
    _ command: FriendCommand, before: Circle, after: Circle, answering: BoxAddress?,
    in calendar: Calendar
  ) {
    var to: [BoxAddress?] = []
    func box(_ circle: Circle, _ id: UUID) -> BoxAddress? {
      circle.index(id).map { circle.people[$0].box }
    }
    switch command {
    case .send(_, let id), .askToTurnIn(_, let id), .answerTurnIn(let id, _), .lend(_, let id),
      .give(_, _, let id), .hearAgain(let id):
      to = [box(after, id)]
    case .takeDown(let id): to = [box(before, id)]
    case .letBack(let id, true): to = [before.returning.first { $0.id == id }?.hello.box]
    case .acceptInvitation: to = [answering]
    // Finishing what "Hang mine" began: these carry an answer that hasn't gone yet.
    case .begin, .startFresh, .useHere:
      to = after.answered.filter { $0.sent == nil }.map(\.link.box)
    default: break
    }
    if before.mine(calendar) != after.mine(calendar) {
      to += after.people.filter { !$0.isQuiet && !$0.isGone }.map(\.box)
    }
    let all = Set(to.compactMap(\.self))
    guard !all.isEmpty else { return nil }
    self.to = all
  }
}

/// The post office, as the friends part may use it. It's the only holder of it here, so `send` below is
/// the only way out.
struct Mail: Sendable {
  private let part: any LettersPart

  init(_ part: any LettersPart) { self.part = part }

  func send(
    _ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date, _ tap: Tap?
  ) async throws(PostError) -> LetterSent {
    // Thanks for a gift waits for a tap: nobody asked for it to be said.
    guard tap.map({ $0.to.contains(box) }) ?? (content.mayWait && !content.isThanks) else {
      return .not
    }
    // Without a tap it's only kept, and goes held with the next `flush`.
    guard tap != nil else {
      try await part.queue(content, to: box, pass: pass, notAfter: notAfter)
      return .gone
    }
    return try await part.send(content, to: box, pass: pass, notAfter: notAfter)
  }

  /// What the post office couldn't hand in when it was tapped. It holds all of it.
  func flush() async throws(PostError) { try await part.flush() }

  // MARK: This person's own box. None of it reaches a friend.

  func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    try await part.openBox(deliverTo: token, after: waited)
  }
  func friendsHere() async throws(PostError) -> FriendsHere { try await part.friendsHere() }
  func waitForICloud() async throws -> ICloudWait { try await part.waitForICloud() }
  func closeBox() async throws(PostError) { try await part.closeBox() }
  func invite(look: WindowLook, timeZone: String?) async throws(PostError) -> Invitation {
    try await part.invite(look: look, timeZone: timeZone)
  }
  func allow(_ pass: WritePass) async throws(PostError) { try await part.allow(pass) }
  func refuse(_ pass: WritePass) async throws(PostError) { try await part.refuse(pass) }
  func end(_ pass: WritePass) async throws(PostError) { try await part.end(pass) }
  func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool {
    try await part.isCancelled(pass)
  }
  func remember(_ about: Data, for pass: WritePass) async throws(PostError) {
    try await part.remember(about, for: pass)
  }
  func remembered() async throws(PostError) -> [Data] { try await part.remembered() }
  func isWaiting(to box: BoxAddress, writtenOnly: Bool = false) async throws(PostError) -> Bool {
    try await part.isWaiting(to: box, writtenOnly: writtenOnly)
  }
  func dropWaiting(to box: BoxAddress) async throws(PostError) {
    try await part.dropWaiting(to: box)
  }
  func read(friends: Set<Data>) async throws(PostError) -> [Received] {
    try await part.read(friends: friends)
  }
  func done(_ ids: Set<String>) async throws(PostError) { try await part.done(ids) }
  func failingSince() async throws(PostError) -> Date? { try await part.failingSince() }
  func link(for invitation: Invitation) -> URL? { part.link(for: invitation) }
  func invitation(from link: URL) -> Invitation? { part.invitation(from: link) }
}
