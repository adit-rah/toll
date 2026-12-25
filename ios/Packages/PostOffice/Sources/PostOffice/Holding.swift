import Foundation
import Promises
import Sealing

// Which iPhone acts for the box: moving it here, asking whether it's still here, and closing it.
extension Post {
  /// Takes the box over at the server, which ends every waiting link and says what passes it has.
  func move(_ state: inout BoxState) async throws(PostError) {
    var mine = try device()
    let number = try number(of: state)
    let before = (holder: state.holder, moved: mine.moved)
    mine.moved = nil
    mine.number = number
    mine.untold = true
    try save(mine)
    state.holder = mine.id
    try save(state)
    do throws(PostError) {
      _ = try await tell(take: true)
    } catch {
      // Not moved: the copy every iPhone shares goes back to what it said.
      mine.moved = before.moved ?? (before.holder == mine.id ? nil : number)
      try save(mine)
      if var left = try load() {
        left.holder = before.holder
        try save(left)
      }
      throw error
    }
    _ = try await tell()
  }

  /// Asks the server, unless it has just said, whether this iPhone still holds the box. Before anything
  /// the server can't check by itself: a note to a friend is left unsigned.
  func confirmHeld() async throws(PostError) {
    if let confirmed, (0..<60).contains(now().timeIntervalSince(confirmed)) { return }
    guard let state = try load() else { return }
    let ownerKey = try ownerKey(of: state)
    try await signed("/collect", state, ["key": ownerKey.urlSafe, "have": [String]()], also: [404])
  }

  public func friendsHere() throws(PostError) -> FriendsHere {
    guard let state = try load(), try !isOff(state) else { return .notFound }
    return try holds(state) ? .here : .elsewhere
  }

  /// Asks the server, whatever this iPhone believes about who holds the box. `movedAway` is its word
  /// that another one does: then only what's on this iPhone goes. `offline` is written down, and
  /// `finishClosingBox` asks again.
  public func closeBox() async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    let made = try madeKeys()
    let current = try stored()
    guard !made.isEmpty || current != nil else { return }
    // Written down first: from here nothing more leaves this phone.
    for number in made.keys { try startClosing(number) }
    if let current { try startClosing(number(of: current)) }
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    try forget()
    try await finishClosing()
  }

  /// Closes every box that's off, and only those. One that can't be closed doesn't stop the others.
  /// A server that says one isn't there, or isn't this phone's, has nothing left to close.
  func finishClosing() async throws(PostError) {
    var closing: [String: PhoneKeys] = [:]
    for (number, box) in try madeKeys() where try isOff(number) { closing[number] = box.keys }
    if let stored = try stored(), try isOff(stored) {
      closing[try number(of: stored)] = stored.keys
    }
    // Boxes older than the newest were left behind by starting fresh, and may be held elsewhere.
    let made = try madeKeys()
    let newest = closing.keys.compactMap { made[$0]?.made }.max() ?? 0
    var failed: PostError?
    for (number, keys) in closing {
      let older = made[number].map { $0.made < newest } ?? false
      do throws(PostError) {
        try await close(BoxState(keys: keys, holder: ""), take: older)
        try eraseStored(number)
      } catch {
        if failed == nil || failed == .movedAway { failed = error }
      }
    }
    if let failed { throw failed }
  }

  private func stored() throws(PostError) -> BoxState? {
    do { return try keys.load(BoxState.self, Self.boxName) } catch { throw .offline }
  }

  /// Looked at again each time: iCloud may have put a new box there meanwhile.
  private func eraseStored(_ number: String) throws(PostError) {
    guard let state = try stored(), try self.number(of: state) == number else { return }
    do { try keys.write(nil, to: Self.boxName) } catch { throw .notSaved }
  }

  /// Goes on closing what this iPhone began to close, from what was kept for it. It asks the server
  /// only to close those, never to open, move or hand over anything, so a box set up since is left as
  /// it is. True when nothing is left to close: their keys are gone, unless another iPhone has taken
  /// the box over and is using them.
  public func finishClosingBox() async -> Bool {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    do throws(PostError) {
      // Nothing kept, nothing written.
      if try madeKeys().isEmpty, try stored() == nil { return true }
      try await finishClosing()
    } catch {
      return error == .movedAway
    }
    return true
  }

  /// For a box the server has erased by itself by now: throws away what was kept for closing it,
  /// without asking. False only if the Keychain wouldn't.
  public func forgetClosingBox() async -> Bool {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    do throws(PostError) {
      if try madeKeys().isEmpty, try stored() == nil { return true }
      var old = try closing()
      for number in try madeKeys().keys where try isOff(number) { old.insert(number) }
      if let stored = try stored(), try isOff(stored) { old.insert(try number(of: stored)) }
      // That it's closing goes last, so a stop on the way leaves it to be found again.
      for number in old {
        try eraseStored(number)
        try forgetBox(number)
        try stopClosing(number)
      }
    } catch {
      return false
    }
    return true
  }

  /// Only once the server has closed it are the other iPhones told it's off: one that's been moved
  /// from must not turn off the one that holds the box.
  private func close(_ box: BoxState, take: Bool = false) async throws(PostError) {
    let number = try number(of: box)
    do throws(PostError) {
      var fields: [String: Any] = ["key": try ownerKey(of: box).urlSafe]
      if take { fields["take"] = true }
      let reply = try await signed("/close", box, fields, also: [403, 404])
      // Keys go only on the server's own word: anything else in the way leaves them.
      struct Said: Decodable { let error: String }
      let code = (try? JSONDecoder().decode(Said.self, from: reply.body))?.error
      guard reply.status < 300 || code == "refused" || code == "boxGone" else { throw .offline }
    } catch .boxGone {
      // Closed before now.
    } catch {
      if error == .movedAway { try stopClosing(number) }
      throw error
    }
    try turnOff(number)
    try stopClosing(number)
    try forgetBox(number)
  }

  /// Starting fresh on this iPhone closes the older box, if its keys ever turn up.
  func closeOlder() async throws(PostError) {
    let all = try madeKeys()
    let me = try device().id
    guard let current = try load(), let made = all[try number(of: current)], made.maker == me
    else { return }
    for (number, older) in all where older.made < made.made {
      try startClosing(number)
      try await close(BoxState(keys: older.keys, holder: me), take: true)
    }
  }
}
