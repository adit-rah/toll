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
  /// Boxes the server wouldn't take a signature for. Not asked to close again until asked for.
  var unsigned: Set<String> = []
  /// How far the server's clock is from this phone's, learned when it says so.
  var ahead = 0.0
  /// When the server last let this iPhone act for the box.
  var confirmed: Date?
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

  /// The person chose to use Friends on this phone: makes a box, or moves theirs here from another
  /// iPhone. Never call it by itself. `token` is Apple's address for notifications, nil if iPhone
  /// hasn't given it yet.
  public func openBox(deliverTo token: Data?, after waited: ICloudWait) async throws(PostError)
    -> BoxAddress
  {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var state = try load()
    var wasOff = false
    if let old = state { wasOff = try isOff(old) }
    // What's still to be closed is closed first: setting up again would end it, and it would stay.
    do throws(PostError) {
      try await finishClosing()
    } catch .movedAway {
      // Another iPhone has it: taking it from there is for the person to say again, knowing that.
      if wasOff, let there = try load(), try !isOff(there) { throw .movedAway }
    }
    state = try load()
    if let left = state, try isOff(left) { state = nil }
    var mine = try device()
    if let token, token != mine.alert {
      mine.alert = token
      mine.untold = true
      try save(mine)
    }
    // Making keys while theirs are on the way would leave them with two boxes.
    guard state != nil || waited.found else { throw .looking }
    let chosen = state ?? BoxState(keys: PhoneKeys(), holder: mine.id)
    let number = try number(of: chosen)
    // A new box's keys are kept first: stopped in between, there are keys to close it with, not a box
    // that's only a number.
    if state == nil { try keep(chosen.keys) }
    // The one place the choice to use a box here is written, before anything about it is sent. If it
    // can't be written, nothing is made or moved.
    do throws(PostError) {
      try choose(number)
    } catch {
      if state == nil { try? forgetBox(number) }
      throw error
    }
    guard let box = state else {
      try save(chosen)
      _ = try await tell()
      return try address(of: chosen)
    }
    let here = try holds(box)
    if here, box.holder == mine.id {
      do throws(PostError) {
        // Asked even with nothing to say: what's kept here can be behind, and the person has just
        // chosen this iPhone. It's here only on the server's answer.
        _ = try await tell(anyway: true)
      } catch .movedAway {
        try await move(box)
      }
    } else {
      try await move(box)
    }
    return try address(of: box)
  }

  public func keysAreHere() async -> Bool { (try? load()) != nil }

  public func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool {
    guard let state = try load() else { return false }
    return try removals(state)[Digest.of(pass.secret)] != nil
  }

  /// A new address for notifications. Does nothing to a box held elsewhere.
  public func deliverAlerts(to token: Data) async throws(PostError) {
    try await deliver(token, as: \.alert)
  }

  /// Apple's second address, for widget refreshes.
  public func deliverWidgets(to token: Data) async throws(PostError) {
    try await deliver(token, as: \.widget)
  }

  private func deliver(_ token: Data, as address: WritableKeyPath<Device, Data?> & Sendable)
    async throws(PostError)
  {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var mine = try device()
    guard mine[keyPath: address] != token else { return }
    mine[keyPath: address] = token
    mine.untold = true
    try save(mine)
    _ = try await tell()
  }

  public func allow(_ pass: WritePass) async throws(PostError) {
    let hash = Digest.of(pass.secret)
    try await change { (state) throws(PostError) in
      let allowed = try self.allowed(state)
      guard try self.removals(state)[hash] == nil, !allowed.contains(hash) else { return }
      guard allowed.count < Numbers.mostPasses else { throw .tooMany }
      try self.addFriend(hash, to: state)
    }
  }

  /// Cancels a pass, for good, and at any hour. It counts here at once; offline, the server hears as
  /// soon as it can be reached. A person's pass takes every link made before with it, since whoever
  /// was removed may hold one. A link's own pass takes only that link.
  public func refuse(_ pass: WritePass) async throws(PostError) {
    try await cancel(pass, keepsLinks: false)
  }

  public func end(_ pass: WritePass) async throws(PostError) {
    try await cancel(pass, keepsLinks: true)
  }

  private func cancel(_ pass: WritePass, keepsLinks: Bool) async throws(PostError) {
    let hash = Digest.of(pass.secret)
    do {
      try await change { (state) throws(PostError) in
        let own = try self.links(state).values.first { $0.pass == hash }
        try self.remove(hash, from: state, ends: own?.ends, keepsLinks: keepsLinks)
      }
    } catch .notNow {
      // Nothing of the box has reached the server, so nobody can write to it.
    }
  }

  public func remember(_ about: Data, for pass: WritePass) async throws(PostError) {
    guard about.count <= Numbers.mostRemembered else { throw .notANote }
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load(), try !isOff(state) else { throw .boxGone }
    guard try holds(state) else { throw .movedAway }
    let hash = Digest.of(pass.secret)
    guard try removals(state)[hash] == nil else { return }
    // A link's pass that something is remembered about has been answered: it's a friend's now, and
    // neither ends with the link nor with a move.
    let waiting = try links(state)
    let answered = waiting.filter { $0.value.pass == hash }.map(\.key)
    let allowed = try allowed(state)
    guard !answered.isEmpty || allowed.contains(hash) else { throw .refused }
    try keep(about: about, hash, of: state)
    guard !answered.isEmpty else { return }
    var mine = try device()
    mine.untold = true
    try save(mine)
    for answer in answered { try removeLink(answer, of: state) }
    _ = try await tell()
  }

  public func remembered() async throws(PostError) -> [Data] {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load(), try !isOff(state) else { return [] }
    guard try holds(state) else { throw .movedAway }
    return try abouts(state)
  }

  public func invite(look: WindowLook, timeZone: String?) async throws(PostError) -> Invitation {
    let pass = WritePass(secret: randomBytes(32).urlSafe)
    let hash = Digest.of(pass.secret)
    let answer = randomBytes(16).urlSafe
    let ends = today + Numbers.linkDays
    // In the night nothing is even written down, so there's nothing to take back.
    guard mayGoNow else { throw .notNow }
    do {
      try await change { (state) throws(PostError) in
        guard try self.waiting(state) < Numbers.mostInvitations,
          try self.allowed(state).count < Numbers.mostPasses
        else { throw .tooMany }
        let removed = self.people(try self.removals(state))
        let link = Link(pass: hash, ends: ends, maker: try self.device().id, known: removed)
        try self.add(link, answer: answer, to: state)
        try self.addFriend(hash, to: state)
      }
    } catch {
      // A link that wasn't given out is cancelled, in case the server did take its pass.
      if let state = try load(), try holds(state) { try remove(hash, from: state, ends: ends) }
      throw error
    }
    guard let box = try box() else { throw .boxGone }
    return Invitation(look: look, box: box, pass: pass, timeZone: timeZone, answer: answer)
  }

  /// The box's address, if there is one. No network.
  public func box() throws(PostError) -> BoxAddress? {
    guard let state = try load(), try !isOff(state) else { return nil }
    return try address(of: state)
  }

  // MARK: notes

  /// The only way anything reaches a friend.
  public func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError)
  {
    try await post(note, in: box, pass: pass, until: nil, release: nil)
  }

  /// `until` is set for what comes from the outbox.
  func post(
    _ note: SealedNote, in box: BoxAddress, pass: WritePass, until: Date?,
    release: Date?
  ) async throws(PostError) {
    var fields: [String: Any] = [
      "box": box.number, "pass": pass.secret, "note": note.bytes.base64EncodedString(),
      "shows": note.shows,
    ]
    if let release {
      fields["held"] = true
      fields["at"] = Int(release.timeIntervalSince1970)
    }
    let body = try encode(fields)
    let reply = try await ask(
      "/leave", body, about: box.number, signature: nil, needsBox: until != nil,
      urgent: release != nil,
      until: until)
    // A release time the server won't take: it says what time it is, and the note is kept.
    if reply.word == .stale {
      throw learnTime(from: reply) ? .notNow : .offline
    }
    guard reply.word == .ok else { throw reply.word.error }
  }

  /// The bare post office: hands over what's waiting and erases it there. The friends part uses
  /// `read`, which erases nothing it hasn't saved first.
  public func collect() async throws(PostError) -> [SealedNote] {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    // No box, no connection.
    guard let state = try load() else { throw .boxGone }
    if try isOff(state) {
      try await finishClosing()
      throw .boxGone
    }
    guard try holds(state) else { throw .movedAway }
    _ = try await tell()
    var all: [Data] = []
    var have: [String] = []
    for _ in 0..<Numbers.mostBatches {
      let batch: [Data]
      do {
        let got = try await fetch(have: have)
        if all.isEmpty, let there = got?.there { _ = try await learn(there) }
        batch = got?.notes ?? []
      } catch {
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
  /// says whether there's `more` behind it and what passes it has. Nil if the box had gone and was
  /// made again.
  func fetch(have: [String]) async throws(PostError) -> Batch? {
    guard var state = try load() else { throw .boxGone }
    let data: Data
    do {
      let ownerKey = try ownerKey(of: state)
      data = try await signed("/collect", state, ["key": ownerKey.urlSafe, "have": have]).body
    } catch .boxGone {
      // Erased after long away, or with no pass: made again. One that was closed stays closed, and
      // nothing of it is written again.
      guard try !isOff(state) else { return nil }
      state.version = 0
      try save(state)
      _ = try await tell()
      return nil
    }
    struct Waiting: Decodable {
      let notes: [String]
      let more: Bool?
      let passes: [String]?
      let version: Int?
    }
    guard let waiting = try? JSONDecoder().decode(Waiting.self, from: data) else { throw .offline }
    // One at a time: a note that can't be read loses only itself.
    let notes = waiting.notes.prefix(Numbers.notesAtOnce).compactMap { Data(urlSafe: $0) }
    var there: There?
    if let passes = waiting.passes, let version = waiting.version {
      there = There(passes: passes, version: version)
    }
    return Batch(notes: notes, more: waiting.more == true, there: there)
  }
}

/// The server's box, as it says it is.
struct There {
  var passes: [String]
  var version: Int

  var isPlausible: Bool {
    version > 0 && version < 1_000_000_000 && passes.count <= Numbers.mostPasses
  }
}

struct Batch {
  var notes: [Data]
  var more: Bool
  var there: There?
}
