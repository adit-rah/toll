import Foundation

/// Erases everything on the list, and remembers what it couldn't until it could.
///
/// Nothing made after it is ever erased: as long as the note on the disk says "everything", the result
/// says nobody can start again.
public struct DeleteEverything: Sendable {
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
    guard begun.isOnlyBox else {
      return await all(EraseNote(asked: begun.asked ?? now, left: Erased.allCases), isNoted: true)
    }
    getReady()
    if begun.box == .elsewhere {
      // Friends was set up here since, so nothing is left to tell.
      if await phone.hasFriends() {
        note.delete()
        return nil
      }
      return EraseResult(left: [], isNoteSafe: true, box: .elsewhere)
    }
    // However long it takes: a box may be opened by another iPhone all that time, and once it's gone
    // the server says so.
    let answer = await phone.finishClosingBox()
    if answer == .noKeys, begun.isTold == true { return nil }
    return settle(answer, begun)
  }

  /// For `heldElsewhere` alone, when they've said they no longer have that iPhone. Only for a tap that
  /// says so, and never part of deleting.
  public func closeFromHere(at now: Date) async -> EraseResult? {
    guard let begun = note.read().value, begun.box == .elsewhere, begun.isOnlyBox else {
      return await goOn(at: now)
    }
    if await phone.hasFriends() { return await goOn(at: now) }
    // First, so that a closing the server doesn't hear of now isn't forgotten.
    let waiting = EraseNote(asked: now, left: [.box])
    note.write(waiting)
    return settle(await phone.closeBox(takingOver: true), waiting)
  }

  /// The person has read `heldElsewhere` or `couldntCheck` and isn't told again.
  public func understood() {
    guard var told = note.read().value, told.isOnlyBox else { return }
    switch told.box {
    case .elsewhere: note.delete()
    case .noKeys:
      told.isTold = true
      note.write(told)
    case .closed, .waiting, nil: break
    }
  }

  /// Only the box was left. Whatever becomes of the note, it can only ever close the old box.
  private func settle(_ answer: BoxAnswer, _ begun: EraseNote) -> EraseResult {
    let left: [Erased] = answer.isKnown ? [] : [.box]
    if answer == .closed {
      note.delete()
    } else if answer != begun.box {
      note.write(EraseNote(asked: begun.asked, left: left, box: answer, isTold: begun.isTold))
    }
    return EraseResult(left: left, isNoteSafe: true, box: answer)
  }

  private func all(_ everything: EraseNote, isNoted: Bool) async -> EraseResult {
    var isNoted = isNoted
    var left: Set<Erased> = []
    var box = BoxAnswer.waiting
    for what in Erased.allCases {
      let isGone: Bool
      if what == .box {
        box = await phone.closeBox(takingOver: false)
        isGone = box.isKnown
      } else {
        isGone = await phone.erase(what, keepingBox: left.contains(.box))
      }
      if !isGone { left.insert(what) }
      // Erasing makes room for a note that had none.
      if !isNoted { isNoted = replace(with: everything) }
    }
    left.subtract([.locks, .files, .keychain])
    left.formUnion(await phone.lookAgain(keepingBox: left.contains(.box)))
    let rest = Erased.allCases.filter(left.contains)
    let isSafe =
      rest.isEmpty && box == .closed
      ? note.delete()
      : note.write(EraseNote(asked: everything.asked, left: rest, box: box)) == .saved
    return EraseResult(left: rest, isNoteSafe: isSafe, box: box)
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
