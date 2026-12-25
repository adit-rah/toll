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

  public func closeBox() async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    guard let state = try load() else { return }
    // Turned off from the iPhone that holds it, or moved there first: from any other, only what's
    // on that iPhone goes. Out of reach, it's written down and told later.
    guard try holds(state) else {
      try forget()
      throw .movedAway
    }
    do throws(PostError) {
      try await confirmHeld()
    } catch .movedAway {
      throw .movedAway
    } catch {}
    // Written down first: from here nothing more leaves this phone.
    for number in try madeKeys().keys { try startClosing(number) }
    try startClosing(number(of: state))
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
    // Boxes older than the newest were left behind by starting fresh, and may be held elsewhere.
    let made = try madeKeys()
    let newest = closing.keys.compactMap { made[$0]?.made }.max() ?? 0
    for (number, keys) in closing {
      let older = made[number].map { $0.made < newest } ?? false
      try await close(BoxState(keys: keys, holder: ""), take: older)
    }
    if let stored, try isOff(stored) {
      do { try keys.write(nil, to: Self.boxName) } catch { throw .notSaved }
    }
  }

  /// Only once the server has closed it are the other iPhones told it's off: one that's been moved
  /// from must not turn off the one that holds the box.
  private func close(_ box: BoxState, take: Bool = false) async throws(PostError) {
    let number = try number(of: box)
    do {
      var fields: [String: Any] = ["key": try ownerKey(of: box).urlSafe]
      if take { fields["take"] = true }
      try await signed("/close", box, fields, also: [404])
    } catch .refused {
    } catch .movedAway {
      try stopClosing(number)
      throw .movedAway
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
