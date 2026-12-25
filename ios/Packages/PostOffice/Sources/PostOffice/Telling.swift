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
    try takeOver(&state)
    try edit(&state)
    try save(state)
    try await tell()
  }

  /// Says what the server hasn't heard, if anything. If the box has changed since this phone last
  /// knew it, the server says what's there, and what's still to be said is said again on top, once.
  func tell() async throws(PostError) {
    for _ in 0..<2 {
      guard var state = try load(), !state.closing, try holds(state) else { return }
      var mine = try device()
      let cancelled = try cancelled()
      guard
        state.version == 0 || !state.pending.isEmpty || !cancelled.unheard.isEmpty || mine.untold
      else { return }
      let wanted = state.allowed(without: cancelled.all)
      // A box being made again is told of every cancelling, the unheard ones first.
      let again = state.version == 0 ? cancelled.all.subtracting(cancelled.unheard) : []
      let saying = Array((cancelled.unheard + again).prefix(Numbers.cancelledAtOnce))
      var fields: [String: Any] = [
        "key": try ownerKey(of: state).urlSafe, "version": state.version, "passes": wanted,
      ]
      if !saying.isEmpty { fields["cancelled"] = saying }
      fields["alert"] = mine.alert?.hex
      fields["widget"] = mine.widget?.hex
      let reply = try await signed("/open", state, fields, also: [409])
      struct Said: Decodable {
        var version: Int?
        var passes: [String]?
        var cancelled: [String]?
      }
      let said = try? JSONDecoder().decode(Said.self, from: reply.body)
      let dead = (said?.cancelled ?? []).filter(wanted.contains)
      for hash in dead { try cancel(hash, heard: true) }
      if reply.status == 409 {
        guard let version = said?.version, let there = said?.passes,
          version > 0, version < 1_000_000_000, there.count <= Numbers.mostPasses
        else { throw .offline }
        state.version = version
        state.passes = there
        try save(state)
        continue
      }
      for hash in saying { try cancel(hash, heard: true) }
      state.passes = wanted.filter { !dead.contains($0) }
      state.pending = []
      state.invitations = state.invitations.filter { !dead.contains($0.value) }
      state.version += 1
      try save(state)
      mine.untold = false
      try save(mine)
      return
    }
    throw .offline
  }

  /// Statuses in `also` come back to the caller; any other refusal is thrown.
  @discardableResult
  func signed(_ path: String, _ state: BoxState, _ fields: [String: Any], also: Set<Int> = [])
    async throws(PostError) -> Answer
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
      if !also.contains(reply.status) { _ = try read(reply) }
      return reply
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
