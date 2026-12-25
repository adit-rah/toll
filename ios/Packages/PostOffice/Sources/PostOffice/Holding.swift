import Foundation
import Promises
import Sealing

/// Where closing the box has got to.
public enum BoxClosing: Sendable, Equatable {
  /// Closed, or there was nothing to close.
  case closed
  /// Another iPhone holds it, and it's still open.
  case elsewhere
  /// The server hasn't answered yet.
  case waiting
  /// This iPhone's keys to it aren't here, so it couldn't be asked.
  case noKeys
}

// Which iPhone acts for the box: moving it here, asking whether it's still here, and closing it.
extension Post {
  /// Takes the box over at the server, which ends every waiting link and says what passes it has.
  func move(_ state: BoxState) async throws(PostError) {
    var mine = try device()
    let number = try number(of: state)
    let before = (holder: state.holder, moved: mine.moved)
    mine.moved = nil
    mine.number = number
    mine.untold = true
    try save(mine)
    // What every iPhone shares is written only once the server has answered.
    do throws(PostError) {
      _ = try await tell(take: true)
    } catch {
      mine.moved = before.moved ?? (before.holder == mine.id ? nil : number)
      try save(mine)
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
    do throws(PostError) {
      try await signed("/collect", state, ["key": ownerKey.urlSafe, "have": [String]()])
    } catch .boxGone {}
  }

  /// With nothing of its own yet, an iPhone holds no box: and asking makes nothing.
  private func isHere(_ state: BoxState) throws(PostError) -> Bool {
    guard try knownDevice() != nil else { return false }
    return try holds(state)
  }

  public func friendsHere() throws(PostError) -> FriendsHere {
    guard let state = try load(), try !isOff(state) else { return .notFound }
    return try isHere(state) ? .here : .elsewhere
  }

  /// Asks the server, whatever this iPhone believes about who holds the box. `movedAway` is its word
  /// that another one does: then only what's on this iPhone goes. `offline` is written down and asked
  /// again later. `looking`: this iPhone's box can't be closed yet, as its keys aren't here.
  public func closeBox() async throws(PostError) { try await closeBox(takingOver: false) }

  /// `takingOver` closes the box in use though another iPhone holds it, as when that one is lost.
  /// Only for someone who asked for exactly that: nothing later takes a box over by itself.
  public func closeBox(takingOver: Bool) async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    unsigned = []
    var numbers = Set(try madeKeys().keys)
    if let current = try stored() { numbers.insert(try number(of: current)) }
    let unseen = try unseen()
    if let unseen { numbers.insert(unseen) }
    guard !numbers.isEmpty else { return try forgetDevice() }
    var inUse: String?
    if takingOver, let state = try load() { inUse = try number(of: state) }
    // Written down first: from here nothing more leaves this phone.
    for number in numbers { try startClosing(number) }
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    try forget()
    do throws(PostError) {
      try await finishClosing(taking: inUse)
    } catch .movedAway {
      if unseen == nil { try forgetDevice() }
      throw .movedAway
    }
    if unseen != nil { throw .looking }
    try forgetDevice()
  }

  /// The box this iPhone last held, when nothing of it is here: iCloud is late, or was turned off.
  private func unseen() throws(PostError) -> String? {
    guard let mine = try knownDevice(), let number = mine.number, mine.moved != number,
      try madeKeys()[number] == nil, try !isMarkedOff(number)
    else { return nil }
    if let state = try stored(), try self.number(of: state) == number { return nil }
    return number
  }

  /// Closes every box that's off, and only those. One that can't be closed doesn't stop the others.
  /// Only `taking` is closed over another iPhone's head.
  func finishClosing(taking: String? = nil) async throws(PostError) {
    var closing: [String: PhoneKeys] = [:]
    for (number, box) in try madeKeys() where try isOff(number) { closing[number] = box.keys }
    if let stored = try stored(), try isOff(stored) {
      closing[try number(of: stored)] = stored.keys
    }
    var failed: PostError?
    for (number, keys) in closing {
      do throws(PostError) {
        guard !unsigned.contains(number) else { throw .refused }
        try await close(BoxState(keys: keys, holder: ""), take: number == taking)
        try eraseStored(number)
      } catch {
        if error == .refused { unsigned.insert(number) }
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

  /// Goes on closing what this iPhone began to close. It asks the server only to close those, never
  /// to open, move or hand over anything, so a box set up since is left as it is.
  public func goOnClosingBox() async -> BoxClosing {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    do throws(PostError) {
      // Nothing kept, nothing written.
      if try madeKeys().isEmpty, try stored() == nil, try knownDevice() == nil { return .closed }
      var isElsewhere = false
      do throws(PostError) {
        try await finishClosing()
      } catch .movedAway {
        isElsewhere = true
      }
      if try unseen() != nil { return .noKeys }
      if let state = try load(), try !isOff(state) {
        if try !isHere(state) { isElsewhere = true }
      }
      if let moved = try knownDevice()?.moved, try !isMarkedOff(moved) { isElsewhere = true }
      // In this turn, so that setting Friends up waits for it.
      try forgetDevice()
      return isElsewhere ? .elsewhere : .closed
    } catch {
      return .waiting
    }
  }

  /// Whether nothing is left for this iPhone to close.
  public func finishClosingBox() async -> Bool {
    let answer = await goOnClosingBox()
    return answer == .closed || answer == .elsewhere
  }

  /// Only once the server has closed it are the other iPhones told it's off: one that's been moved
  /// from must not turn off the one that holds the box.
  private func close(_ box: BoxState, take: Bool = false) async throws(PostError) {
    let number = try number(of: box)
    do throws(PostError) {
      var fields: [String: Any] = ["key": try ownerKey(of: box).urlSafe]
      if take { fields["take"] = true }
      try await signed("/close", box, fields)
    } catch .boxGone {
      // The server's word that there's no such box.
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
