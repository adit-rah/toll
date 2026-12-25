import Foundation
import Promises
import Sealing

/// How anything is said to the server.
extension Post {
  var today: Int { Sealer.day(now()) }

  /// Writes a change down, then tells the server. A second change waits its turn.
  func change(_ edit: (inout BoxState) throws(PostError) -> Void) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard var state = try load(), !state.closing else { throw .boxGone }
    try edit(&state)
    try save(state)
    try await tell()
  }

  /// Says what the server hasn't heard, if anything. Another of this person's iPhones may have said
  /// something newer, and then this one writes nothing; before collecting, that isn't a failure.
  func tell(beforeCollecting: Bool = false) async throws(PostError) {
    guard var state = try load(), !state.closing, !state.news.isEmpty else { return }
    var fields: [String: Any] = [
      "key": try ownerKey(of: state).urlSafe, "version": state.version,
    ]
    if state.news.contains(.passes) {
      fields["passes"] = state.passes.map { Digest.of($0.secret) }
    }
    if state.news.contains(.alert) { fields["alert"] = state.alert?.hex }
    if state.news.contains(.widget) { fields["widget"] = state.widget?.hex }
    do {
      let older = beforeCollecting ? 409 : nil
      guard try await signed("/open", state, fields, shrug: older) != nil else { return }
    } catch .boxGone {
      // Part of it isn't enough to make the box again, and only a long absence is a reason to.
      guard !state.news.contains(.passes), today - state.heard >= Numbers.longAwayDays else {
        throw .boxGone
      }
      return try await reopen()
    }
    state.news = []
    state.heard = today
    try save(state)
  }

  func reopen() async throws(PostError) {
    guard var state = try load() else { return }
    state.changed(.passes, .alert, .widget)
    try save(state)
    try await tell()
  }

  /// Once a week is near enough, and spares the other iPhones the news.
  func heardToday() throws(PostError) {
    guard var state = try load(), today - state.heard >= 7 else { return }
    state.heard = today
    try save(state)
  }

  /// Nil if the answer was the status the caller said it can live with.
  @discardableResult
  func signed(_ path: String, _ state: BoxState, _ fields: [String: Any], shrug: Int? = nil)
    async throws(PostError) -> Data?
  {
    let number: String
    do { number = try state.number } catch { throw .offline }
    for correction in [true, false] {
      var all = fields
      all["box"] = number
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
        let stale = try? JSONDecoder().decode(Stale.self, from: reply.body),
        // A server's number is checked before it's used: nothing absurd becomes a time.
        stale.now > 0, stale.now < 1e11
      {
        ahead = stale.now - now().timeIntervalSince1970
        continue
      }
      return reply.status == shrug ? nil : try read(reply)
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
  func ask(_ path: String, _ body: Data, signature: String?, needsBox: Bool = false)
    async throws(PostError) -> Answer
  {
    var waits = Numbers.retryAfter[...]
    while true {
      // Looked at before every try: a retry can cross midnight, or Friends being turned off.
      if path != "/close" {
        if !mayGoNow { throw .notNow }
        let state = try load()
        if state?.closing == true || (needsBox && state == nil) { throw .boxGone }
      }
      if let reply = try? await wire.post(path, body: body, signature: signature),
        reply.status < 500
      {
        return reply
      }
      guard let wait = waits.popFirst() else { throw .offline }
      await pause(wait)
    }
  }

  func read(_ reply: Answer) throws(PostError) -> Data {
    struct Said: Decodable { let error: String }
    let code = (try? JSONDecoder().decode(Said.self, from: reply.body))?.error
    switch reply.status {
    case 200, 204: return reply.body
    case 400: throw .notANote
    case 403: throw .refused
    // Only the server's own word for it: any other 404 is something in the way.
    case 404 where code == "boxGone": throw .boxGone
    case 410 where code == "closed": throw .boxGone
    case 429: throw .tooMany
    // 409 too: another of this person's iPhones has said something newer. Nothing is written here.
    default: throw .offline
    }
  }

  func encode(_ fields: [String: Any]) throws(PostError) -> Data {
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

  func save(_ state: BoxState) throws(PostError) {
    do { try keys.save(state, Self.boxName) } catch { throw .notSaved }
  }

  func address(of state: BoxState) throws(PostError) -> BoxAddress {
    do {
      return BoxAddress(number: try state.number, publicKey: try state.keys.publicKey())
    } catch {
      throw .offline
    }
  }

  func ownerKey(of state: BoxState) throws(PostError) -> Data {
    do { return try state.keys.ownerKey() } catch { throw .offline }
  }
}

extension Data {
  var hex: String { map { String(format: "%02x", $0) }.joined() }
}
