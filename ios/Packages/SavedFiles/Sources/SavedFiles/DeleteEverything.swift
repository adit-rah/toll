import Foundation

/// Erases everything on the list, and remembers what it couldn't until it could.
///
/// Nothing made after it is ever erased: as long as the note on the disk says "everything", the result
/// says nobody can start again.
public struct DeleteEverything: Sendable {
  /// The server erases a box nobody opens after 90 days, at most 8 days later.
  static let boxLasts: TimeInterval = 98 * 86_400

  private let note: SavedStore<EraseNote>
  private let ready: SavedStore<EraseNote>
  private let phone: any ErasingPhone
  private let shared: URL
  private let disk: any Disk

  /// `shared` is the folder the app shares with its extensions. Nil never happens for these files.
  public init?(phone: any ErasingPhone, shared: URL, disk: any Disk = PhoneDisk()) {
    guard let note = SavedStore<EraseNote>(.erasing, in: shared, disk: disk),
      let ready = SavedStore<EraseNote>(.eraseReady, in: shared, disk: disk)
    else { return nil }
    self.note = note
    self.ready = ready
    self.phone = phone
    self.shared = shared
    self.disk = disk
  }

  /// Someone asked for it, and said yes. It begins only once that's written down, so that one that's
  /// cut off is always finished.
  public func start(at now: Date) async -> EraseResult {
    let everything = EraseNote(asked: now, left: Erased.allCases)
    guard useReadyNote() || replace(with: everything) else { return .notBegun }
    return await all(everything)
  }

  /// For every launch, before anything else is read or written. Nil when nothing was asked or it's done.
  public func goOn(at now: Date) async -> EraseResult? {
    let begun: EraseNote
    switch note.read() {
    case .value(let note): begun = note
    // Somebody asked, and what's left can't be known now. Whatever is written would be at risk.
    case .shut: return EraseResult(left: Erased.allCases, isNoteSafe: false)
    case .nothing, .newer, .unreadable:
      getReady()
      return nil
    }
    let asked = begun.asked ?? now
    guard begun.isOnlyLeftovers else {
      return await all(EraseNote(asked: asked, left: Erased.allCases))
    }
    getReady()
    var left: [Erased] = []
    for what in begun.left {
      let isGone =
        if what == .box {
          await closeOldBox(askedAt: asked, now: now)
        } else if let names = begun.names?[what.rawValue] {
          await eraseNamed(what, names)
        } else {
          await phone.erase(what, keepingBox: begun.left.contains(.box))
        }
      if !isGone { left.append(what) }
    }
    // However this goes, the note can only ever reach what was left.
    if left.isEmpty {
      note.delete()
    } else if left != begun.left {
      note.write(EraseNote(asked: asked, left: left, names: begun.names))
    }
    return EraseResult(left: left, isNoteSafe: true)
  }

  /// Those of the noted ones that are still there. Gone ones aren't asked for again, so a note that
  /// couldn't be shortened does nothing twice.
  private func eraseNamed(_ what: Erased, _ names: [String]) async -> Bool {
    guard let there = await phone.names(of: what) else { return false }
    let still = names.filter(Set(there).contains)
    guard !still.isEmpty else { return true }
    return await phone.erase(what, named: still)
  }

  /// Goes on with closing the box that was there, and never a newer one.
  private func closeOldBox(askedAt asked: Date, now: Date) async -> Bool {
    if await phone.finishClosingBox() { return true }
    guard now.timeIntervalSince(asked) > Self.boxLasts else { return false }
    return await phone.forgetClosingBox()
  }

  private func all(_ everything: EraseNote) async -> EraseResult {
    var left: Set<Erased> = []
    for what in Erased.allCases {
      let isGone =
        what == .box
        ? await phone.closeBox() : await phone.erase(what, keepingBox: left.contains(.box))
      if !isGone { left.insert(what) }
    }
    left.subtract([.locks, .files, .keychain])
    left.formUnion(await phone.lookAgain(keepingBox: left.contains(.box)))
    let rest = Erased.allCases.filter(left.contains)
    // Nothing can have been set up yet, so whatever is there now is from before.
    var names: [String: [String]] = [:]
    for what in rest where what.isNamed { names[what.rawValue] = await phone.names(of: what) }
    let new = EraseNote(asked: everything.asked, left: rest, names: names.isEmpty ? nil : names)
    let isSafe = rest.isEmpty ? note.delete() : note.write(new) == .saved
    return EraseResult(left: rest, isNoteSafe: isSafe, isNamed: new.isNamed)
  }

  /// Giving the ready note its real name takes no room.
  private func useReadyNote() -> Bool {
    guard ready.read().value == .ready else { return false }
    return
      (try? disk.move(
        shared.appendingPathComponent(ready.saved.file.id),
        over: shared.appendingPathComponent(note.saved.file.id))) != nil
  }

  /// A note that nobody can read, or from a newer version, is about something this one goes over again.
  private func replace(with new: EraseNote) -> Bool {
    switch note.write(new) {
    case .saved: true
    case .newer: note.delete() && note.write(new) == .saved
    case .notNow, .failed: false
    }
  }

  private func getReady() {
    if ready.read().value != .ready { ready.write(.ready) }
  }
}
