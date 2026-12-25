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
    if let old = state, try isOff(old) {
      try await finishClosing()
      state = try load()
    }
    var mine = try device()
    if let token, token != mine.alert {
      mine.alert = token
      mine.untold = true
      try save(mine)
    }
    let made = state == nil ? PhoneKeys() : nil
    if let made { try keep(made) }
    var box: BoxState
    if let state { box = state } else { box = BoxState(keys: made ?? PhoneKeys(), holder: mine.id) }
    if state == nil { try save(box) }
    try takeOver(&box)
    _ = try await tell()
    return try address(of: box)
  }

  public func keysAreHere() async -> Bool { (try? load()) != nil }

  public func isCancelled(_ pass: WritePass) async throws(PostError) -> Bool {
    try removals()[Digest.of(pass.secret)] != nil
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
    _ = try await tell()
  }

  public func allow(_ pass: WritePass) async throws(PostError) {
    let hash = Digest.of(pass.secret)
    try await change { (state) throws(PostError) in
      let allowed = try self.allowed(state)
      guard try self.removals()[hash] == nil, !allowed.contains(hash) else { return }
      guard allowed.count < Numbers.mostPasses else { throw .tooMany }
      try self.addFriend(hash, to: state)
    }
  }

  /// Cancels a pass, for good, and at any hour. It counts here at once; offline, the server hears as
  /// soon as it can be reached. A person's pass takes every link still waiting with it, since whoever
  /// was removed may hold one. A link's own pass takes only that link.
  public func refuse(_ pass: WritePass) async throws(PostError) {
    let hash = Digest.of(pass.secret)
    do {
      try await change { (state) throws(PostError) in
        let links = try self.links(state).values
        let own = links.first { $0.pass == hash }
        try self.remove(hash, ends: own?.ends)
        guard own == nil else { return }
        for link in links { try self.remove(link.pass, ends: link.ends, voided: true) }
      }
    } catch .notNow {
      // Nothing of the box has reached the server, so nobody can write to it.
    }
  }

  public func invite(look: WindowLook, timeZone: String?) async throws(PostError) -> Invitation {
    let pass = WritePass(secret: randomBytes(32).urlSafe)
    let hash = Digest.of(pass.secret)
    let answer = randomBytes(16).urlSafe
    let ends = today + Numbers.linkDays
    do {
      try await change { (state) throws(PostError) in
        guard try self.invited(state).count < Numbers.mostInvitations,
          try self.allowed(state).count < Numbers.mostPasses
        else { throw .tooMany }
        try self.add(Link(pass: hash, ends: ends), answer: answer, to: state)
        try self.addFriend(hash, to: state)
      }
    } catch {
      // A link that wasn't given out is cancelled, in case the server did take its pass.
      try remove(hash, ends: ends)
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

  public func closeBox() async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load() else { return }
    // Written down first: from here nothing more leaves this phone.
    for number in try madeKeys().keys { try turnOff(number) }
    try turnOff(number(of: state))
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    try forget()
    try await finishClosing()
  }

  /// Closes every box that's off. A server that says one isn't there, or isn't this phone's, has
  /// nothing left to close.
  func finishClosing() async throws(PostError) {
    var closing: [String: PhoneKeys] = [:]
    for (number, box) in try madeKeys() where try isOff(number) { closing[number] = box.keys }
    let stored: BoxState?
    do { stored = try keys.load(BoxState.self, Self.boxName) } catch { throw .offline }
    if let stored, try isOff(stored) { closing[try number(of: stored)] = stored.keys }
    for (number, made) in closing {
      let box = BoxState(keys: made, holder: "")
      do {
        let ownerKey = try ownerKey(of: box)
        try await signed("/close", box, ["key": ownerKey.urlSafe], also: [404])
      } catch .refused {
      }
      try forgetBox(number)
    }
    if let stored, try isOff(stored) {
      do { try keys.write(nil, to: Self.boxName) } catch { throw .notSaved }
    }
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
    if try isOff(state) {
      try await finishClosing()
      throw .boxGone
    }
    guard try holds(state) else { return [] }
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
      // the server says so.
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
