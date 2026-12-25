import Foundation
import Promises
import Sealing

/// What this phone keeps about its box. It travels to a new iPhone with the Keychain.
struct BoxState: Codable, Sendable {
  /// What the server hasn't heard yet. Only that is said, so a second iPhone that's behind never
  /// repeats an old list over a newer one.
  enum News: String, Codable { case passes, alert, widget }

  var keys: PhoneKeys
  var passes: [WritePass] = []
  /// Links waiting for an answer: each one's secret, and its pass.
  var invitations: [String: WritePass] = [:]
  var alert: Data?
  var widget: Data?
  /// Rises with every change. The server takes nothing older than it has.
  var version = 0
  var news: Set<News> = []
  /// The day the server was last reached, near enough.
  var heard: Int
  /// Friends is off and the server hasn't heard yet.
  var closing = false

  /// Worked out from the signing key, so nobody else can ever claim it.
  var number: String {
    get throws { Digest.data(try keys.ownerKey()).prefix(16).urlSafe }
  }

  mutating func changed(_ what: News...) {
    version += 1
    news.formUnion(what)
  }
}

/// The phone's side of the post office. Until `openBox` is called there's no box, and every call but
/// `leave` comes back without touching the network. Between midnight and 5:00 am by this phone's clock
/// nothing but closing the box touches it.
public actor Post: PostPart, LettersPart {
  static let boxName = "post.box"
  let wire: any Wire
  /// Keys and passes. Synced to the person's other iPhones.
  let keys: any Safe
  /// Notes waiting to go, and notes already taken. Stays on this phone.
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

  /// Opens a box, or tells the server where to deliver now. `token` is Apple's address for
  /// notifications; nil means "no news", as iPhone may not have given it yet. In the night, a box
  /// with nothing new to say answers from the phone.
  public func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var state = try load()
    if state?.closing == true {
      try await finishClosing()
      state = nil
    }
    var box = state ?? BoxState(keys: PhoneKeys(), heard: today)
    let moved = token != nil && token != box.alert
    if state == nil || moved {
      box.alert = token ?? box.alert
      box.changed(.passes)
      if box.alert != nil { box.news.insert(.alert) }
      try save(box)
    }
    try await tell()
    return try address(of: box)
  }

  /// Apple's second address, for widget refreshes. It does nothing until there's a box.
  public func deliverWidgets(to token: Data) async throws(PostError) {
    do {
      try await change { (state) throws(PostError) in
        guard state.widget != token else { return }
        state.widget = token
        state.changed(.widget)
      }
    } catch .boxGone {}
  }

  public func allow(_ pass: WritePass) async throws(PostError) {
    try await change { (state) throws(PostError) in
      guard !state.passes.contains(pass) else { return }
      guard state.passes.count < Numbers.mostPasses else { throw .tooMany }
      state.passes.append(pass)
      state.changed(.passes)
    }
  }

  /// Cancels a pass. Offline, it's cancelled as soon as the server can be reached.
  public func refuse(_ pass: WritePass) async throws(PostError) {
    try await change { (state) throws(PostError) in
      state.invitations = state.invitations.filter { $0.value != pass }
      guard state.passes.contains(pass) else { return }
      state.passes.removeAll { $0 == pass }
      state.changed(.passes)
    }
  }

  public func invite(look: WindowLook, name: String, timeZone: String?) async throws(PostError)
    -> Invitation
  {
    let pass = WritePass(secret: randomBytes(32).urlSafe)
    let answer = randomBytes(16).urlSafe
    do {
      try await change { (state) throws(PostError) in
        guard state.invitations.count < Numbers.mostInvitations,
          state.passes.count < Numbers.mostPasses
        else { throw .tooMany }
        state.passes.append(pass)
        state.invitations[answer] = pass
        state.changed(.passes)
      }
    } catch {
      // A link the server may never hear of isn't given out, or kept.
      try? await refuse(pass)
      throw error
    }
    guard let box = try box() else { throw .boxGone }
    return Invitation(
      look: look, name: name, box: box, pass: pass, timeZone: timeZone, answer: answer)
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
      try await signed("/close", state, ["key": ownerKey.urlSafe], shrug: 404)
    } catch .refused {
    }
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
    try await tell(beforeCollecting: true)
    var all: [Data] = []
    var have: [String] = []
    for _ in 0..<Numbers.mostBatches {
      let batch: [Data]
      do { batch = try await fetch(have: have) } catch {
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

  /// One batch of what's waiting. The server erases what `have` names and hands over the rest.
  func fetch(have: [String]) async throws(PostError) -> [Data] {
    guard let state = try load() else { throw .boxGone }
    let data: Data?
    do {
      data = try await signed("/collect", state, ["have": have])
    } catch .boxGone {
      // Long away, it was erased: the same box and passes again, so friends can write. Otherwise
      // another of this person's iPhones closed it, and it stays closed.
      guard today - state.heard >= Numbers.longAwayDays else { throw .boxGone }
      try await reopen()
      return []
    }
    try heardToday()
    struct Waiting: Decodable { let notes: [String] }
    guard let data, let waiting = try? JSONDecoder().decode(Waiting.self, from: data) else {
      throw .offline
    }
    // One at a time: a note that can't be read loses only itself.
    return waiting.notes.prefix(Numbers.notesAtOnce).compactMap { Data(urlSafe: $0) }
  }
}
