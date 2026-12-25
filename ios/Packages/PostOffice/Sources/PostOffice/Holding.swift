import Foundation
import Promises
import Sealing

// Which iPhone acts for the box: moving it here, asking whether it's still here, and the requests that
// close one.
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

  /// Closes every box that's off, and only those. One that can't be closed doesn't stop the others.
  func finishClosing() async throws(PostError) {
    var closing: [String: PhoneKeys] = [:]
    for (number, box) in try madeKeys() where try isOff(number) { closing[number] = box.keys }
    if let stored = try stored(), try isOff(stored) {
      closing[try number(of: stored)] = stored.keys
    }
    var failed: PostError?
    for (number, keys) in closing {
      do throws(PostError) {
        guard !unsigned.contains(number) else { throw .refused }
        try await askToClose(BoxState(keys: keys, holder: ""))
        try eraseStored(number)
      } catch {
        if error == .refused { unsigned.insert(number) }
        if failed == nil || failed == .movedAway { failed = error }
      }
    }
    if let failed { throw failed }
  }

  func stored() throws(PostError) -> BoxState? {
    do { return try keys.load(BoxState.self, Self.boxName) } catch { throw .offline }
  }

  /// Looked at again each time: iCloud may have put a new box there meanwhile.
  func eraseStored(_ number: String) throws(PostError) {
    guard let state = try stored(), try self.number(of: state) == number else { return }
    do { try keys.write(nil, to: Self.boxName) } catch { throw .notSaved }
  }

  /// Only once the server has closed it are the other iPhones told it's off: one that's been moved
  /// from must not turn off the one that holds the box.
  func askToClose(_ box: BoxState, take: Bool = false) async throws(PostError) {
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
      try await askToClose(BoxState(keys: older.keys, holder: me), take: true)
    }
  }
}
