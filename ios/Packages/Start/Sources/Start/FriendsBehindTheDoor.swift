import Foundation
import Promises

final class DooredFriends: FriendsPart {
  let part: any FriendsPart
  let door: Door

  init(_ part: any FriendsPart, _ door: Door) {
    self.part = part
    self.door = door
  }

  func friends(at now: Date) -> [Friend] { door.isShut ? [] : part.friends(at: now) }
  func myLook() -> WindowLook? { door.isShut ? nil : part.myLook() }
  func goodnight() -> Goodnight { part.goodnight() }
  func showFirst() -> ShowFirst { part.showFirst() }
  func window(of friend: Friend, at now: Date) -> FriendWindow { part.window(of: friend, at: now) }
  func note(at now: Date) -> (from: Friend, Note)? { door.isShut ? nil : part.note(at: now) }

  func now(at now: Date) -> FriendsNow {
    door.isShut ? FriendsNow(place: .unread, mayWrite: false) : part.now(at: now)
  }

  func send(_ command: FriendCommand, at now: Date) async -> Bool {
    guard door.enter() else { return false }
    defer { door.leave() }
    return await part.send(command, at: now)
  }

  func lookAgain(at now: Date) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await part.lookAgain(at: now)
  }
}

final class DooredLetters: LettersPart {
  let part: any LettersPart
  let door: Door

  init(_ part: any LettersPart, _ door: Door) {
    self.part = part
    self.door = door
  }

  private func inside<T: Sendable>(
    _ work: (any LettersPart) async throws(PostError) -> T
  ) async throws(PostError) -> T {
    guard door.enter() else { throw .notSaved }
    defer { door.leave() }
    return try await work(part)
  }

  func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    try await inside { part throws(PostError) in
      try await part.openBox(deliverTo: token, after: waited)
    }
  }
  func friendsHere() async throws(PostError) -> FriendsHere {
    try await inside { part throws(PostError) in try await part.friendsHere() }
  }
  func deliverAlerts(to token: Data) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.deliverAlerts(to: token) }
  }
  func keysAreHere() async -> Bool {
    guard door.enter() else { return false }
    defer { door.leave() }
    return await part.keysAreHere()
  }
  func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool {
    try await inside { part throws(PostError) in try await part.isCancelled(pass) }
  }
  func closeBox() async throws(PostError) {
    try await inside { part throws(PostError) in try await part.closeBox() }
  }
  func deliverWidgets(to token: Data) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.deliverWidgets(to: token) }
  }
  func invite(look: WindowLook, timeZone: String?) async throws(PostError) -> Invitation {
    try await inside { part throws(PostError) in
      try await part.invite(look: look, timeZone: timeZone)
    }
  }
  func allow(_ pass: WritePass) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.allow(pass) }
  }
  func refuse(_ pass: WritePass) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.refuse(pass) }
  }
  func end(_ pass: WritePass) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.end(pass) }
  }
  func remember(_ about: Data, for pass: WritePass) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.remember(about, for: pass) }
  }
  func remembered() async throws(PostError) -> [Data] {
    try await inside { part throws(PostError) in try await part.remembered() }
  }
  func isWaiting(to box: BoxAddress, writtenOnly: Bool) async throws(PostError) -> Bool {
    try await inside { part throws(PostError) in
      try await part.isWaiting(to: box, writtenOnly: writtenOnly)
    }
  }
  func dropWaiting(to box: BoxAddress) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.dropWaiting(to: box) }
  }
  func send(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError) -> LetterSent
  {
    try await inside { part throws(PostError) in
      try await part.send(content, to: box, pass: pass, notAfter: notAfter)
    }
  }
  func queue(_ content: NoteContent, to box: BoxAddress, pass: WritePass, notAfter: Date)
    async throws(PostError)
  {
    try await inside { part throws(PostError) in
      try await part.queue(content, to: box, pass: pass, notAfter: notAfter)
    }
  }
  func flush() async throws(PostError) {
    try await inside { part throws(PostError) in try await part.flush() }
  }
  func read(friends: Set<Data>) async throws(PostError) -> [Received] {
    try await inside { part throws(PostError) in try await part.read(friends: friends) }
  }
  func done(_ ids: Set<String>) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.done(ids) }
  }
  func failingSince() async throws(PostError) -> Date? {
    try await inside { part throws(PostError) in try await part.failingSince() }
  }
  func link(for invitation: Invitation) -> URL? { part.link(for: invitation) }
  func invitation(from link: URL) -> Invitation? { part.invitation(from: link) }
}

final class DooredPost: PostPart {
  let part: any PostPart
  let door: Door

  init(_ part: any PostPart, _ door: Door) {
    self.part = part
    self.door = door
  }

  private func inside<T: Sendable>(
    _ work: (any PostPart) async throws(PostError) -> T
  ) async throws(PostError) -> T {
    guard door.enter() else { throw .notSaved }
    defer { door.leave() }
    return try await work(part)
  }

  func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    try await inside { part throws(PostError) in
      try await part.openBox(deliverTo: token, after: waited)
    }
  }
  func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.leave(note, in: box, pass: pass) }
  }
  func collect() async throws(PostError) -> [SealedNote] {
    try await inside { part throws(PostError) in try await part.collect() }
  }
  func allow(_ pass: WritePass) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.allow(pass) }
  }
  func refuse(_ pass: WritePass) async throws(PostError) {
    try await inside { part throws(PostError) in try await part.refuse(pass) }
  }
  func closeBox() async throws(PostError) {
    try await inside { part throws(PostError) in try await part.closeBox() }
  }
}
