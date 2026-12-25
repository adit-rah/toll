import Foundation
import Promises
import Sealing

/// The phone's side of the post office. Until `openBox` is called there's no box, and every call but
/// `leave` comes back without touching the network. Between midnight and 5:00 am by this phone's clock
/// nothing but closing the box touches it.
public actor Post: PostPart, LettersPart {
  let wire: any Wire
  /// Keys and passes. Synced to the person's other iPhones.
  let keys: any Safe
  /// Notes waiting to go, notes already taken, and `Device`. Stays on this phone.
  let kept: any Safe
  /// The address invitation links are made from.
  let links: URL
  let now: @Sendable () -> Date
  let calendar: @Sendable () -> Calendar
  let pause: @Sendable (Int) async -> Void
  /// How far the server's clock is from this phone's, learned when it says so.
  var ahead = 0.0
  var taken: Set<Lane> = []
  var waiting: [Lane: [CheckedContinuation<Void, Never>]] = [:]

  public init(
    wire: any Wire, keys: any Safe, kept: any Safe, links: URL,
    now: @escaping @Sendable () -> Date = { Date() },
    calendar: @escaping @Sendable () -> Calendar = { Calendar.autoupdatingCurrent },
    pause: @escaping @Sendable (Int) async -> Void = { try? await Task.sleep(for: .seconds($0)) }
  ) {
    self.wire = wire
    self.keys = keys
    self.kept = kept
    self.links = links
    self.now = now
    self.calendar = calendar
    self.pause = pause
  }

  // MARK: the box

  /// The person is using friends on this phone: opens a box if there's none, and takes it over from
  /// their other iPhones.
  /// `token` is Apple's address for notifications, nil if iPhone hasn't given it yet.
  public func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var state = try load()
    if state?.closing == true {
      try await finishClosing()
      state = nil
    }
    var mine = try device()
    if let token, token != mine.alert {
      mine.alert = token
      mine.untold = true
      try save(mine)
    }
    var box = state ?? BoxState(keys: PhoneKeys(), holder: mine.id)
    if state == nil { try save(box) }
    try takeOver(&box)
    try await tell()
    return try address(of: box)
  }

  public func keysAreHere() async -> Bool { (try? load()) != nil }

  public func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool {
    try cancelled().all.contains(Digest.of(pass.secret))
  }

  /// Apple's second address, for widget refreshes.
  public func deliverWidgets(to token: Data) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var mine = try device()
    guard mine.widget != token else { return }
    mine.widget = token
    mine.untold = true
    try save(mine)
    try await tell()
  }

  public func allow(_ pass: WritePass) async throws(PostError) {
    let hash = Digest.of(pass.secret)
    try await change { (state) throws(PostError) in
      let cancelled = try self.cancelled().all
      let allowed = state.allowed(without: cancelled)
      guard !cancelled.contains(hash), !allowed.contains(hash) else { return }
      guard allowed.count < Numbers.mostPasses else { throw .tooMany }
      state.pending.append(hash)
    }
  }

  /// Cancels a pass, for good. Offline, the server hears as soon as it can be reached.
  public func refuse(_ pass: WritePass) async throws(PostError) {
    let hash = Digest.of(pass.secret)
    try await change { (state) throws(PostError) in
      try self.cancel(hash, heard: false)
      state.invitations = state.invitations.filter { $0.value != hash }
      state.pending.removeAll { $0 == hash }
    }
  }

  public func invite(look: WindowLook, timeZone: String?) async throws(PostError) -> Invitation {
    let pass = WritePass(secret: randomBytes(32).urlSafe)
    let hash = Digest.of(pass.secret)
    let answer = randomBytes(16).urlSafe
    do {
      try await change { (state) throws(PostError) in
        guard state.invitations.count < Numbers.mostInvitations,
          state.allowed(without: try self.cancelled().all).count < Numbers.mostPasses
        else { throw .tooMany }
        state.pending.append(hash)
        state.invitations[answer] = hash
      }
    } catch {
      // A link that wasn't given out is cancelled, in case the server did take its pass.
      try await forgetInvitation(answer, hash)
      throw error
    }
    guard let box = try box() else { throw .boxGone }
    return Invitation(look: look, box: box, pass: pass, timeZone: timeZone, answer: answer)
  }

  private func forgetInvitation(_ answer: String, _ hash: String) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard var state = try load(), state.invitations[answer] != nil else { return }
    try cancel(hash, heard: false)
    state.pending.removeAll { $0 == hash }
    state.invitations[answer] = nil
    try save(state)
  }

  /// The box's address, if there is one. No network.
  public func box() throws(PostError) -> BoxAddress? {
    guard let state = try load(), !state.closing else { return nil }
    return try address(of: state)
  }

  public func closeBox() async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard var state = try load() else { return }
    state.closing = true
    state.passes = []
    state.pending = []
    state.invitations = [:]
    // Written down first: from here nothing more leaves this phone.
    try save(state)
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    try forget()
    try await finishClosing()
  }

  /// A server that says the box isn't there, or isn't this phone's, has nothing left to close.
  func finishClosing() async throws(PostError) {
    guard let state = try load() else { return }
    do {
      let ownerKey = try ownerKey(of: state)
      try await signed("/close", state, ["key": ownerKey.urlSafe], also: [404])
    } catch .refused {
    }
    try forgetCancelled()
    do { try keys.write(nil, to: Self.boxName) } catch { throw .notSaved }
  }

  // MARK: notes

  /// The only way anything reaches a friend.
  public func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError)
  {
    try await post(note, in: box, pass: pass, fromOutbox: false)
  }

  func post(_ note: SealedNote, in box: BoxAddress, pass: WritePass, fromOutbox: Bool)
    async throws(PostError)
  {
    let body = try encode([
      "box": box.number, "pass": pass.secret, "note": note.bytes.base64EncodedString(),
      "shows": note.shows,
    ])
    _ = try read(try await ask("/leave", body, signature: nil, needsBox: fromOutbox))
  }

  /// The bare post office: hands over what's waiting and erases it there. The friends part uses
  /// `read`, which erases nothing it hasn't saved first.
  public func collect() async throws(PostError) -> [SealedNote] {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    // No box, no connection.
    guard let state = try load() else { throw .boxGone }
    if state.closing {
      try await finishClosing()
      throw .boxGone
    }
    guard try holds(state) else { return [] }
    try await tell()
    var all: [Data] = []
    var have: [String] = []
    for _ in 0..<Numbers.mostBatches {
      let batch: [Data]
      do { batch = try await fetch(have: have).notes } catch {
        // What's in hand is handed over; the server still has it too.
        if all.isEmpty { throw error }
        break
      }
      if batch.isEmpty { break }
      all += batch.filter { !all.contains($0) }
      have = batch.map { Digest.of($0) }
    }
    // Whether it showed was the sender's business with the server; it no longer matters here.
    return all.map { SealedNote(bytes: $0, shows: false) }
  }

  /// One batch of what's waiting. The server erases what `have` names and hands over the rest, and
  /// says whether there's `more` behind it.
  func fetch(have: [String]) async throws(PostError) -> (notes: [Data], more: Bool) {
    guard var state = try load() else { throw .boxGone }
    let data: Data
    do {
      data = try await signed("/collect", state, ["have": have]).body
    } catch .boxGone {
      // Erased after long away, or with no pass: made again. One that was closed stays closed, and
      // the server says so.
      state.version = 0
      try save(state)
      try await tell()
      return ([], false)
    }
    struct Waiting: Decodable {
      let notes: [String]
      let more: Bool?
    }
    guard let waiting = try? JSONDecoder().decode(Waiting.self, from: data) else { throw .offline }
    // One at a time: a note that can't be read loses only itself.
    let notes = waiting.notes.prefix(Numbers.notesAtOnce).compactMap { Data(urlSafe: $0) }
    return (notes, waiting.more == true)
  }
}
