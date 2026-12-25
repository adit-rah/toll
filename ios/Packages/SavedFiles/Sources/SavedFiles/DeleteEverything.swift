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

  /// Someone asked for it, and said yes.
  public func start(at now: Date) async -> EraseResult {
    let everything = EraseNote(asked: now, left: Erased.allCases)
    let isNoted = useReadyNote() || replace(with: everything)
    return await all(everything, isNoted: isNoted)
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
    guard begun.isOnlyBox else {
      return await all(EraseNote(asked: asked, left: Erased.allCases), isNoted: true)
    }
    getReady()
    var isGone = await phone.finishClosingBox()
    if !isGone, now.timeIntervalSince(asked) > Self.boxLasts {
      isGone = await phone.forgetClosingBox()
    }
    // This note can only ever close the old box, whether or not it goes now.
    if isGone { note.delete() }
    return EraseResult(left: isGone ? [] : [.box], isNoteSafe: true)
  }

  private func all(_ everything: EraseNote, isNoted: Bool) async -> EraseResult {
    var isNoted = isNoted
    var left: Set<Erased> = []
    for what in Erased.allCases {
      let isGone =
        what == .box
        ? await phone.closeBox() : await phone.erase(what, keepingBox: left.contains(.box))
      if !isGone { left.insert(what) }
      // Erasing makes room for a note that had none.
      if !isNoted { isNoted = replace(with: everything) }
    }
    left.subtract([.locks, .files, .keychain])
    left.formUnion(await phone.lookAgain(keepingBox: left.contains(.box)))
    let rest = Erased.allCases.filter(left.contains)
    let isSafe =
      rest.isEmpty
      ? note.delete()
      : note.write(EraseNote(asked: everything.asked, left: rest)) == .saved
    return EraseResult(left: rest, isNoteSafe: isSafe)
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
