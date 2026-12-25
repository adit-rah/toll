import Foundation
import Promises
import Sealing

/// How anything is said to the server.
extension Post {
  var today: Int { Sealer.day(now()) }

  /// Writes a change down, then tells the server. A second change waits its turn.
  func change(_ edit: (BoxState) throws(PostError) -> Void) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load(), try !isOff(state) else { throw .boxGone }
    guard try holds(state) else { throw .movedAway }
    try edit(state)
    _ = try await tell()
  }

  /// Takes the server's word for what it has, then says what's missing or shouldn't be there.
  func learn(_ there: There) async throws(PostError) -> Bool {
    guard there.isPlausible, var state = try load() else { throw .offline }
    state.passes = there.passes
    state.version = there.version
    try save(state)
    return try await tell()
  }

  /// Says what the server hasn't heard, if anything, or everything if `anyway`. If the box has
  /// changed since this phone last knew it, the server says what's there, and it's said again on top,
  /// once. In the night only removals go. `take` moves the box here. True if something was said.
  func tell(anyway: Bool = false, take: Bool = false) async throws(PostError) -> Bool {
    var anyway = anyway
    var said = false
    for _ in 0..<2 {
      guard var state = try load(), try !isOff(state), try holds(state) else { return said }
      var mine = try device()
      // Nothing is written for a move until the server has made it.
      if !take { try endLinks(state) }
      let removals = try removals(state)
      // A link that has ended by itself needs no telling.
      let standing = removals.filter { $0.value.ends.map { $0 > today } ?? true }
      let unheard = standing.filter { !$0.value.heard }
      let allowed = Array(try allowed(state).prefix(Numbers.mostPasses))
      guard
        anyway || take || state.version == 0 || Set(allowed) != Set(state.passes)
          || !unheard.isEmpty
          || mine.untold
      else { return said }
      // At night, only what stops someone: a person's removal, and the links it voided.
      let void = try voided(state)
      let voidPasses = Set(try links(state).filter { void.contains($0.key) }.values.map(\.pass))
      let urgent =
        !mayGoNow && !take
        && unheard.contains { $0.value.ends == nil || voidPasses.contains($0.key) }
      let wanted = urgent ? state.passes.filter { removals[$0] == nil } : allowed
      // A box being made again is told of every removal, the unheard ones first.
      let again = state.version == 0 ? standing.filter { $0.value.heard } : [:]
      let saying = unheard.keys.sorted() + again.keys.sorted()
      let people = Array(
        saying.filter { removals[$0]?.ends == nil }.prefix(Numbers.cancelledAtOnce))
      // Both lists together stay within what one request may hold.
      let spent = saying.filter { removals[$0]?.ends != nil }
        .prefix(Numbers.cancelledAtOnce - people.count)
      var fields: [String: Any] = [
        "key": try ownerKey(of: state).urlSafe, "version": state.version, "passes": wanted,
      ]
      if !people.isEmpty { fields["cancelled"] = people }
      if !spent.isEmpty {
        fields["spent"] = Dictionary(
          uniqueKeysWithValues: spent.map { ($0, removals[$0]?.ends ?? 0) })
      }
      if take { fields["take"] = true }
      if !urgent {
        fields["alert"] = mine.alert?.hex
        fields["widget"] = mine.widget?.hex
      }
      let reply = try await signed("/open", state, fields, also: [409], urgent: urgent)
      struct Said: Decodable {
        var version: Int?
        var passes: [String]?
        var cancelled: [String]?
        /// Links' passes that are gone, each with its link's last day.
        var spent: [String: Int]?
      }
      let answer = try? JSONDecoder().decode(Said.self, from: reply.body)
      let gone = (answer?.cancelled ?? []) + (answer?.spent ?? [:]).keys
      let dead = gone.filter(wanted.contains)
      let linkEnds = Dictionary(
        try links(state).values.map { ($0.pass, $0.ends) }, uniquingKeysWith: max)
      for hash in dead {
        let ends = answer?.spent?[hash] ?? linkEnds[hash]
        try remove(hash, from: state, ends: ends, heard: true)
      }
      if reply.status == 409 {
        guard let version = answer?.version, let passes = answer?.passes,
          There(passes: passes, version: version).isPlausible
        else { throw .offline }
        state.version = version
        state.passes = passes
        try save(state)
        said = true
        anyway = false
        continue
      }
      for hash in people + spent { try remove(hash, from: state, heard: true) }
      // Moved here: the server says what it has and what's gone, however old this copy is.
      if take, let version = answer?.version, let passes = answer?.passes,
        There(passes: passes, version: version).isPlausible
      {
        for hash in gone {
          try remove(hash, from: state, ends: answer?.spent?[hash], heard: true)
        }
        state.passes = passes
        state.version = version
        try save(state)
        try endLinks(state, all: true)
        return true
      }
      state.passes = wanted.filter { !dead.contains($0) }
      state.version += 1
      try save(state)
      if take { try endLinks(state, all: true) }
      if !urgent {
        mine.untold = false
        try save(mine)
      }
      return true
    }
    throw .offline
  }

  /// Statuses in `also` come back to the caller; any other refusal is thrown.
  @discardableResult
  func signed(
    _ path: String, _ state: BoxState, _ fields: [String: Any], also: Set<Int> = [],
    urgent: Bool = false
  ) async throws(PostError) -> Answer {
    let number = try number(of: state)
    let mark = try device().mark(for: number)
    for correction in [true, false] {
      var all = fields
      all["box"] = number
      all["holder"] = mark
      all["stamp"] = Int(now().timeIntervalSince1970 + ahead)
      let body = try encode(all)
      let signature: String
      do {
        signature = try state.keys.sign(Data("\(path)\n".utf8) + body).base64EncodedString()
      } catch {
        throw .offline
      }
      let reply = try await ask(path, body, signature: signature, urgent: urgent)
      struct Stale: Decodable { let now: Double }
      if reply.status == 401, correction,
        let stale = try? JSONDecoder().decode(Stale.self, from: reply.body),
        // A server's number is checked before it's used: nothing absurd becomes a time.
        stale.now > 0, stale.now < 1e11
      {
        ahead = stale.now - now().timeIntervalSince1970
        continue
      }
      struct Refused: Decodable { let error: String }
      if reply.status == 409,
        (try? JSONDecoder().decode(Refused.self, from: reply.body))?.error == "elsewhere"
      {
        var mine = try device()
        // Closing an old box says nothing about where the one in use is.
        if path != "/close" || mine.number == nil || mine.number == number {
          mine.moved = number
          try save(mine)
        }
        throw .movedAway
      }
      // Closed, here or from another of this person's iPhones: off for all of them.
      if reply.status == 410 { try turnOff(number) }
      if !also.contains(reply.status) { _ = try read(reply) }
      // A box being closed isn't the one in use, so it vouches for nothing.
      if reply.status < 300, path != "/close" { confirmed = now() }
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
  /// never tried again. In the night it asks only what a person asked for that no friend can see:
  /// to close the box, or, when `urgent`, to cancel a pass.
  func ask(
    _ path: String, _ body: Data, signature: String?, needsBox: Bool = false, urgent: Bool = false
  ) async throws(PostError) -> Answer {
    var waits = Numbers.retryAfter[...]
    while true {
      // Looked at before every try: a retry can cross midnight, or Friends being turned off.
      if path != "/close" {
        if !urgent, !mayGoNow { throw .notNow }
        if let state = try load() {
          if try isOff(state) { throw .boxGone }
        } else if needsBox {
          throw .boxGone
        }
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
