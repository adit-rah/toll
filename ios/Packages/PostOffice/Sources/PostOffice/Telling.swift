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
  /// `zoneCanWait` is for a collect, which has to be the first to hear that a box has gone.
  func tell(anyway: Bool = false, take: Bool = false, zoneCanWait: Bool = false)
    async throws(PostError) -> Bool
  {
    var anyway = anyway
    var said = false
    for _ in 0..<2 {
      guard var state = try load(), try !isOff(state) else { return said }
      // A move is asked for before this iPhone's copy says it holds the box.
      if !take { guard try holds(state) else { return said } }
      var mine = try device()
      if take { state.holder = mine.id }
      // Nothing is written for a move until the server has made it.
      if !take { try endLinks(state) }
      let removals = try removals(state)
      // A link that has ended by itself needs no telling.
      let standing = removals.filter { $0.value.ends.map { $0 > today } ?? true }
      let unheard = standing.filter { !$0.value.heard }
      let allowed = Array(try allowed(state).prefix(Numbers.mostPasses))
      // Held notes are given out by this clock.
      let zone = calendar().timeZone.secondsFromGMT(for: now()) / 60
      guard
        anyway || take || state.version == 0 || Set(allowed) != Set(state.passes)
          || !unheard.isEmpty
          || mine.untold || (!zoneCanWait && mine.zone != zone)
      else { return said }
      // At night, only what stops someone: a person's removal, and the links it voided.
      let void = try voided(state)
      let voidPasses = Set(try links(state).filter { void.contains($0.key) }.values.map(\.pass))
      let urgent =
        !mayGoNow && !take
        && unheard.contains {
          ($0.value.ends == nil && $0.value.keepsLinks != true) || voidPasses.contains($0.key)
        }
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
        // A link's pass ends at the server when the link does, if nobody answers it.
        "until": Dictionary(
          try links(state).values.filter { wanted.contains($0.pass) }.map { ($0.pass, $0.ends) },
          uniquingKeysWith: max),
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
        fields["zone"] = zone
      }
      let reply = try await signed("/open", state, fields, urgent: urgent)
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
      if reply.word == .changed {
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
        mine.zone = zone
        try save(mine)
      }
      return true
    }
    throw .offline
  }

  /// Comes back only with good news: done, what `/open` says has changed, or closed to a `/close`.
  @discardableResult
  func signed(
    _ path: String, _ state: BoxState, _ fields: [String: Any], urgent: Bool = false
  ) async throws(PostError) -> Reply {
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
      let reply = try await ask(path, body, about: number, signature: signature, urgent: urgent)
      switch reply.word {
      case .ok, .changed: break
      case .closed where path == "/close": break
      case .stale:
        struct Stale: Decodable { let now: Double }
        // A server's number is checked before it's used: nothing absurd becomes a time.
        guard correction, let stale = try? JSONDecoder().decode(Stale.self, from: reply.body),
          stale.now > 0, stale.now < 1e11
        else { throw .offline }
        ahead = stale.now - now().timeIntervalSince1970
        continue
      case .moved:
        var mine = try device()
        // Closing another box says nothing about where the one last used here is, only about that one.
        if path != "/close" || mine.number == nil || mine.number == number {
          mine.moved = number
        } else {
          mine.others = (mine.others ?? []).union([number])
        }
        try save(mine)
        throw .movedAway
      case .closed:
        // Closed, here or from another of this person's iPhones: off for all of them.
        try turnOff(number)
        throw .boxGone
      case .gone, .refused, .tooMany, .notANote: throw reply.word.error
      }
      // A box being closed isn't the one in use, so it vouches for nothing.
      if path != "/close" { confirmed = now() }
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
    _ path: String, _ body: Data, about box: String, signature: String?, needsBox: Bool = false,
    urgent: Bool = false, until: Date? = nil
  ) async throws(PostError) -> Reply {
    var waits = Numbers.retryAfter[...]
    while true {
      // Looked at before every try: a retry can cross midnight, or Friends being turned off.
      if let until, now() >= until { throw .notNow }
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
        guard let said = reply.reply(to: path, about: box) else { throw .offline }
        return said
      }
      guard let wait = waits.popFirst() else { throw .offline }
      await pause(wait)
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
