import Foundation
import Promises
import Sealing

/// What this phone keeps about its box. It travels to a new iPhone with the Keychain.
struct BoxState: Codable, Sendable {
  var number: String
  var keys: PhoneKeys
  var passes: [WritePass] = []
  var alert: Data?
  var widget: Data?
  /// The server doesn't yet have what's written here.
  var behind = true
  /// Friends is off and the server hasn't heard yet.
  var closing = false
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
  private let calendar: @Sendable () -> Calendar
  private let pause: @Sendable (Int) async -> Void
  /// How far the server's clock is from this phone's, learned when it says so.
  private var ahead = 0.0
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
  /// notifications.
  public func openBox(deliverTo token: Data?) async throws(PostError) -> BoxAddress {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var state = try load()
    if state?.closing == true {
      try await finishClosing()
      state = nil
    }
    var box = state ?? BoxState(number: randomBytes(16).urlSafe, keys: PhoneKeys())
    // Nil means "no news", not "stop delivering": iPhone may not have given the address yet.
    let news = state == nil || box.behind || (token != nil && token != box.alert)
    box.alert = token ?? box.alert
    // In the night, a box with nothing new to say answers from the phone.
    if news || mayGoNow {
      box.behind = true
      try save(box)
      try await tell()
    }
    return try address(of: box)
  }

  /// Apple's second address, for widget refreshes. It does nothing until there's a box.
  public func deliverWidgets(to token: Data) async throws(PostError) {
    do { try await change { $0.widget = token } } catch .boxGone {}
  }

  public func allow(_ pass: WritePass) async throws(PostError) {
    try await change { if !$0.passes.contains(pass) { $0.passes.append(pass) } }
  }

  /// Cancels a pass. Offline, it's cancelled as soon as the server can be reached.
  public func refuse(_ pass: WritePass) async throws(PostError) {
    try await change { $0.passes.removeAll { $0 == pass } }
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
    try save(state)
    // Nothing more leaves this phone, whether or not the server can be reached just now.
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    try forget()
    try await finishClosing()
  }

  func finishClosing() async throws(PostError) {
    guard let state = try load() else { return }
    try await signed("/close", state, [:])
    do { try keys.write(nil, to: Self.boxName) } catch { throw .offline }
  }

  // MARK: notes

  /// The only way anything reaches a friend.
  public func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) async throws(PostError)
  {
    let body = try encode([
      "box": box.number, "pass": pass.secret, "note": note.bytes.base64EncodedString(),
      "shows": note.shows,
    ])
    _ = try read(try await ask("/leave", body, signature: nil))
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
    if state.behind { try await tell() }
    var all: [Data] = []
    var have: [String] = []
    for _ in 0..<Numbers.mostBatches {
      let batch: [Data]
      do { batch = try await fetch(state, have: have) } catch {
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
  func fetch(_ state: BoxState, have: [String]) async throws(PostError) -> [Data] {
    let data: Data
    do {
      data = try await signed("/collect", state, ["have": have])
    } catch .boxGone {
      // Erased after 90 days away. The same number and passes, so friends can write again.
      try await tell()
      return []
    }
    struct Waiting: Decodable { let notes: [Data] }
    guard let waiting = try? JSONDecoder().decode(Waiting.self, from: data) else { throw .offline }
    return waiting.notes
  }

  // MARK: telling the server

  private func change(_ edit: (inout BoxState) -> Void) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard var state = try load(), !state.closing else { throw .boxGone }
    edit(&state)
    state.behind = true
    try save(state)
    try await tell()
  }

  /// Says everything about the box. Sent whole, so a lost call is put right by the next.
  func tell() async throws(PostError) {
    guard var state = try load() else { return }
    let ownerKey: Data
    do { ownerKey = try state.keys.ownerKey() } catch { throw .offline }
    var fields: [String: Any] = [
      "key": ownerKey.urlSafe, "passes": state.passes.map { Digest.of($0.secret) },
    ]
    fields["alert"] = state.alert?.hex
    fields["widget"] = state.widget?.hex
    try await signed("/open", state, fields)
    state.behind = false
    try save(state)
  }

  @discardableResult
  func signed(_ path: String, _ state: BoxState, _ fields: [String: Any])
    async throws(PostError) -> Data
  {
    for correction in [true, false] {
      var all = fields
      all["box"] = state.number
      all["stamp"] = Int(now().timeIntervalSince1970 + ahead)
      let body = try encode(all)
      let signature: String
      do {
        signature = try state.keys.sign(Data("\(path)\n".utf8) + body).base64EncodedString()
      } catch {
        throw .offline
      }
      let reply = try await ask(path, body, signature: signature)
      struct Stale: Decodable { let now: Double }
      if reply.status == 401, correction,
        let stale = try? JSONDecoder().decode(Stale.self, from: reply.body)
      {
        ahead = stale.now - now().timeIntervalSince1970
        continue
      }
      return try read(reply)
    }
    throw .offline
  }

  /// Whether the server may be asked anything at this moment. In the small hours nothing is: a note
  /// arriving then, or a trace of the phone at the server, would say someone was awake.
  public static func mayGo(at now: Date, in calendar: Calendar) -> Bool {
    let hour = calendar.component(.hour, from: now)
    return !(Numbers.quietFrom..<Numbers.quietUntil).contains(hour)
  }

  var mayGoNow: Bool { Self.mayGo(at: now(), in: calendar()) }

  /// The one way to the server. Tries again when nothing comes back or the server fails; a refusal is
  /// never tried again. In the night it asks nothing but to close the box, which a person asked for.
  private func ask(_ path: String, _ body: Data, signature: String?) async throws(PostError)
    -> Answer
  {
    var waits = Numbers.retryAfter[...]
    while true {
      // Looked at before every try: a retry can cross midnight.
      if path != "/close", !mayGoNow { throw .notNow }
      if let reply = try? await wire.post(path, body: body, signature: signature),
        reply.status < 500
      {
        return reply
      }
      guard let wait = waits.popFirst() else { throw .offline }
      await pause(wait)
    }
  }

  private func read(_ reply: Answer) throws(PostError) -> Data {
    struct Said: Decodable { let error: String }
    let code = (try? JSONDecoder().decode(Said.self, from: reply.body))?.error
    switch reply.status {
    case 200, 204: return reply.body
    case 400: throw .notANote
    case 403: throw .refused
    // Only the server's own word for it: any other 404 is something in the way.
    case 404 where code == "boxGone": throw .boxGone
    case 429: throw .tooMany
    default: throw .offline
    }
  }

  private func encode(_ fields: [String: Any]) throws(PostError) -> Data {
    guard let data = try? JSONSerialization.data(withJSONObject: fields, options: .sortedKeys)
    else {
      throw .notANote
    }
    return data
  }

  // MARK: kept on the phone. What can't be read now is tried later, and never written over.

  func load() throws(PostError) -> BoxState? {
    do { return try keys.load(BoxState.self, Self.boxName) } catch { throw .offline }
  }

  private func save(_ state: BoxState) throws(PostError) {
    do { try keys.save(state, Self.boxName) } catch { throw .offline }
  }

  private func address(of state: BoxState) throws(PostError) -> BoxAddress {
    do { return BoxAddress(number: state.number, publicKey: try state.keys.publicKey()) } catch {
      throw .offline
    }
  }
}

extension Data {
  var hex: String { map { String(format: "%02x", $0) }.joined() }
}
