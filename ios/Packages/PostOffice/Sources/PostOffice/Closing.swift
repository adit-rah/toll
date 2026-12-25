import Foundation
import Promises
import Sealing

// Closing boxes: for turning Friends off, and for deleting everything, which is told about each box
// there's any sign of and calls none closed without the server's word.

/// Where closing one box has got to.
public enum BoxClosing: Sendable, Equatable {
  case closed
  /// Another iPhone holds it, and it's still open.
  case elsewhere
  /// The server hasn't answered, or nothing can be read just now.
  case waiting
  /// This iPhone's keys to it aren't here, so it couldn't be asked.
  case noKeys
}

extension Post {
  /// Asks the server, whatever this iPhone believes about who holds the box. `movedAway` is its word
  /// that another one does: then only what's on this iPhone goes. `offline` is written down and asked
  /// again later. `looking`: a box of theirs can't be closed yet, as its keys aren't here.
  public func closeBox() async throws(PostError) {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    unsigned = []
    var numbers = Set(try madeKeys().keys)
    if let current = try stored() { numbers.insert(try number(of: current)) }
    let unseen = try unseen()
    numbers.formUnion(unseen)
    // Written down first: from here nothing more leaves this phone.
    for number in numbers { try startClosing(number) }
    // A note on its way out is waited for only now: it sees the mark and goes no further.
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    if !numbers.isEmpty { try forget() }
    var isElsewhere = false
    do throws(PostError) {
      try await finishClosing()
    } catch .movedAway {
      isElsewhere = true
    }
    if !unseen.isEmpty { throw .looking }
    let isKnown = try isKnownElsewhere()
    if isElsewhere || isKnown { throw .movedAway }
  }

  /// Every box there's any sign of, here or in iCloud, but those the server has said are closed and
  /// nothing is left of. One whose forgetting was stopped half way is seen until it's finished.
  public func boxesSeen() throws(PostError) -> Set<String> {
    var left = try named()
    left.formUnion(try madeKeys().keys)
    if let state = try stored() { left.insert(try number(of: state)) }
    let mine = try knownDevice()
    left.formUnion(mine?.closing?.keys.map { $0 } ?? [])
    for number in [mine?.number, mine?.moved].compactMap(\.self) where try !isMarkedOff(number) {
      left.insert(number)
    }
    return left
  }

  /// Closes these, for deleting everything, and says where each has got to.
  public func close(_ boxes: Set<String>) async -> [String: BoxClosing] {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    unsigned = []
    let allWaiting = Dictionary(uniqueKeysWithValues: boxes.map { ($0, BoxClosing.waiting) })
    do throws(PostError) {
      // All written down before the first is asked about.
      for number in boxes where try !isMarkedOff(number) { try startClosing(number) }
    } catch {
      return allWaiting
    }
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    do throws(PostError) { try forget() } catch { return allWaiting }
    var answers: [String: BoxClosing] = [:]
    for number in boxes { answers[number] = await closing(number) }
    return answers
  }

  /// Goes on with them at later launches. One that's in use here again, and isn't being closed, was
  /// set up again: it's left out.
  public func goOnClosing(_ boxes: Set<String>) async -> [String: BoxClosing] {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    var answers: [String: BoxClosing] = [:]
    for number in boxes {
      do throws(PostError) {
        if let state = try load(), try self.number(of: state) == number, try !isOff(state),
          try isOurs(state)
        {
          continue
        }
        // Without its keys there's nothing to write down: it's asked about again when they come.
        if try keysTo(number) != nil, try !isMarkedOff(number) { try startClosing(number) }
        answers[number] = await closing(number)
      } catch {
        answers[number] = .waiting
      }
    }
    return answers
  }

  private func closing(_ number: String) async -> BoxClosing {
    do throws(PostError) {
      if try isMarkedOff(number) {
        try stopClosing(number)
        try eraseStored(number)
        try forgetBox(number)
        return .closed
      }
      guard let keys = try keysTo(number) else {
        guard try knownDevice()?.moved == number else { return .noKeys }
        try stopClosing(number)
        return .elsewhere
      }
      guard !unsigned.contains(number) else { return .waiting }
      try await askToClose(BoxState(keys: keys, holder: ""))
      try eraseStored(number)
      return .closed
    } catch {
      if error == .refused { unsigned.insert(number) }
      return error == .movedAway ? .elsewhere : .waiting
    }
  }

  private func keysTo(_ number: String) throws(PostError) -> PhoneKeys? {
    if let made = try madeKeys()[number] { return made.keys }
    guard let state = try stored(), try self.number(of: state) == number else { return nil }
    return state.keys
  }

  /// Whether nothing is left for this iPhone to close.
  public func finishClosingBox() async -> Bool {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    do throws(PostError) {
      // Nothing kept, nothing written.
      if try boxesSeen().isEmpty { return true }
      do throws(PostError) { try await finishClosing() } catch .movedAway {}
      return try unseen().isEmpty
    } catch {
      return false
    }
  }

  /// Erases this iPhone's own mark, unless the box in use is here or something is still being closed,
  /// which takes the mark. In a turn of its own, so setting Friends up waits for it. False if the mark
  /// stays for that, or the Keychain couldn't be read or written.
  public func letGo() async -> Bool {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    do throws(PostError) {
      guard try knownDevice() != nil else { return true }
      if let state = try load(), try !isOff(state), try isOurs(state) { return true }
      let mine = try knownDevice()
      guard mine?.closing?.isEmpty ?? true else { return false }
      do { try kept.write(nil, to: Self.deviceName) } catch { throw .notSaved }
      return true
    } catch {
      return false
    }
  }

  /// The server has said another iPhone holds it, and nothing since says it's closed.
  private func isKnownElsewhere() throws(PostError) -> Bool {
    guard let moved = try knownDevice()?.moved else { return false }
    return try !isMarkedOff(moved)
  }

  /// This iPhone set the box up or moved it here, and nothing says it has gone since. One with nothing
  /// of its own yet holds no box.
  private func isOurs(_ state: BoxState) throws(PostError) -> Bool {
    guard let mine = try knownDevice(), state.holder == mine.id else { return false }
    return try holds(state)
  }

  /// Boxes there's word of here with no keys to ask about them: iCloud is late, or was turned off.
  private func unseen() throws(PostError) -> Set<String> {
    var numbers = try boxesSeen()
    if let moved = try knownDevice()?.moved { numbers.remove(moved) }
    if let state = try stored() { numbers.remove(try number(of: state)) }
    numbers.subtract(try madeKeys().keys)
    var unseen: Set<String> = []
    for number in numbers where try !isMarkedOff(number) { unseen.insert(number) }
    return unseen
  }
}
