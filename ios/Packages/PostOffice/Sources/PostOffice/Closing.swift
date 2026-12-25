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
    // A note on its way out is waited for only now: it sees the wish and goes no further.
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    if !numbers.isEmpty { try forget() }
    var isElsewhere = false
    do throws(PostError) {
      try await finishClosing(asking: numbers)
    } catch .movedAway {
      isElsewhere = true
    }
    if !unseen.isEmpty { throw .looking }
    let isKnown = try isKnownElsewhere()
    if isElsewhere || isKnown { throw .movedAway }
  }

  /// For deleting everything: the wish to close is written for every box there's any sign of, here or
  /// in iCloud, then each is asked about, and each gets its own answer. None is called closed without
  /// the server's word. Nil when the boxes can't be read or the wishes can't be written: nothing has
  /// begun.
  public func deleteBoxes() async -> [String: BoxClosing]? {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    unsigned = []
    let boxes: Set<String>
    do throws(PostError) {
      boxes = try boxesSeen()
      for number in boxes { try startClosing(number) }
      // This iPhone's mark may stay for long: Apple's addresses don't stay with it.
      if var mine = try knownDevice() {
        (mine.alert, mine.widget, mine.untold) = (nil, nil, false)
        try save(mine)
      }
    } catch {
      return nil
    }
    await enter(.outgoing)
    defer { leaveTurn(.outgoing) }
    do throws(PostError) { try forget() } catch { return nil }
    return await closings(boxes)
  }

  /// Goes on with it at later launches, asking only about boxes still to be closed. It never writes a
  /// new wish, so a box chosen to be used here since is left alone. Empty when no wish is left, nil
  /// when that can't be read.
  public func goOnClosing() async -> [String: BoxClosing]? {
    await enter(.owner)
    defer { leaveTurn(.owner) }
    let boxes: Set<String>
    do throws(PostError) {
      boxes = Set(try knownDevice()?.closing?.keys.map { $0 } ?? [])
    } catch {
      return nil
    }
    return await closings(boxes)
  }

  private func closings(_ boxes: Set<String>) async -> [String: BoxClosing] {
    var answers: [String: BoxClosing] = [:]
    for number in boxes { answers[number] = await closing(number) }
    letGo()
    return answers
  }

  /// Every box there's any sign of, but those the server has said are closed and nothing is left of.
  func boxesSeen() throws(PostError) -> Set<String> {
    var left = try named()
    left.formUnion(try madeKeys().keys)
    if let state = try stored() { left.insert(try number(of: state)) }
    let mine = try knownDevice()
    left.formUnion(mine?.closing?.keys.map { $0 } ?? [])
    let known = (mine?.elsewhere ?? []).union([mine?.number].compactMap(\.self))
    for number in known where try !isMarkedOff(number) {
      left.insert(number)
    }
    return left
  }

  private func closing(_ number: String) async -> BoxClosing {
    do throws(PostError) {
      if try isMarkedOff(number) {
        try forgetClosed(number)
        return .closed
      }
      let isElsewhere = try knownDevice()?.elsewhere.contains(number) == true
      // Without keys nobody can know, whatever was heard before: it may be closed by now.
      guard let keys = try keysTo(number) else { return .noKeys }
      do throws(PostError) {
        guard !unsigned.contains(number) else { throw .refused }
        try await askToClose(BoxState(keys: keys, holder: ""))
        return .closed
      } catch {
        if error == .refused { unsigned.insert(number) }
        return error == .movedAway || isElsewhere ? .elsewhere : .waiting
      }
    } catch {
      return .waiting
    }
  }

  private func keysTo(_ number: String) throws(PostError) -> PhoneKeys? {
    if let made = try madeKeys()[number] { return made.keys }
    guard let state = try stored(), try self.number(of: state) == number else { return nil }
    return state.keys
  }

  /// This iPhone's own mark goes by itself once no wish is left and no box is in use here. One that
  /// can't be read or written stays, and is looked at again.
  private func letGo() {
    do throws(PostError) {
      guard let mine = try knownDevice(), mine.closing?.isEmpty ?? true else { return }
      if let number = mine.number, try !isMarkedOff(number) { return }
      do { try kept.write(nil, to: Self.deviceName) } catch { throw .notSaved }
    } catch {}
  }

  /// The server has said another iPhone holds it, and nothing since says it's closed.
  private func isKnownElsewhere() throws(PostError) -> Bool {
    for number in try knownDevice()?.elsewhere ?? [] where try !isMarkedOff(number) { return true }
    return false
  }

  /// Boxes there's word of here with no keys to ask about them: iCloud is late, or was turned off.
  func unseen() throws(PostError) -> Set<String> {
    var numbers = try boxesSeen()
    numbers.subtract(try knownDevice()?.elsewhere ?? [])
    if let state = try stored() { numbers.remove(try number(of: state)) }
    numbers.subtract(try madeKeys().keys)
    var unseen: Set<String> = []
    for number in numbers where try !isMarkedOff(number) { unseen.insert(number) }
    return unseen
  }
}
