import Foundation
import Promises
import Sealing

// Which iPhone acts for the box: moving it here, asking whether it's still here, and the requests that
// close one.
extension Post {
  /// Takes the box over at the server, which ends every waiting link and says what passes it has.
  /// Asking again after a lost answer ends the same way.
  func move(_ state: BoxState) async throws(PostError) {
    var mine = try device()
    mine.untold = true
    try save(mine)
    // Until the server answers, nothing here or in iCloud says the box has come.
    _ = try await tell(take: true)
    mine = try device()
    mine.moved = nil
    mine.others?.remove(try number(of: state))
    try save(mine)
    _ = try await tell()
  }

  /// Asks the server, unless it has just said, whether this iPhone still holds the box. Before anything
  /// the server can't check by itself: a note to a friend is left unsigned.
  func confirmHeld(anyHour: Bool = false) async throws(PostError) {
    if let confirmed, (0..<60).contains(now().timeIntervalSince(confirmed)) { return }
    guard let state = try load() else { return }
    let ownerKey = try ownerKey(of: state)
    do throws(PostError) {
      try await signed(
        "/collect", state, ["key": ownerKey.urlSafe, "have": [String]()], urgent: anyHour)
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

  /// Closes every box that's off, and those in `asked`, and only those. One that can't be closed
  /// doesn't stop the others.
  func finishClosing(asking asked: Set<String> = []) async throws(PostError) {
    var closing: [String: PhoneKeys] = [:]
    for (number, box) in try madeKeys() {
      let isOff = try isOff(number)
      if isOff || asked.contains(number) { closing[number] = box.keys }
    }
    if let stored = try stored() {
      let number = try number(of: stored)
      let isOff = try isOff(number)
      if isOff || asked.contains(number) { closing[number] = stored.keys }
    }
    var failed: PostError?
    for (number, keys) in closing {
      do throws(PostError) {
        guard !unsigned.contains(number) else { throw .refused }
        try await askToClose(BoxState(keys: keys, holder: ""))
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
  /// from must not turn off the one that holds the box. The wish to close is ended last, so that a
  /// launch after one stopped half way finishes it.
  func askToClose(_ box: BoxState, take: Bool = false) async throws(PostError) {
    let number = try number(of: box)
    do throws(PostError) {
      var fields: [String: Any] = ["key": try ownerKey(of: box).urlSafe]
      if take { fields["take"] = true }
      try await signed("/close", box, fields)
    } catch .boxGone {
      // The server's word that there's no such box.
    } catch {
      // Another iPhone holds it: the wish stays here, and nothing is left beside the keys it shares.
      if error == .movedAway { try unmarkClosing(number) }
      throw error
    }
    try turnOff(number)
    try forgetClosed(number)
  }

  func forgetClosed(_ number: String) throws(PostError) {
    try eraseStored(number)
    try forgetBox(number)
    try stopClosing(number)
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
