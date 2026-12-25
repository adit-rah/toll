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
      let everything = EraseNote(
        asked: begun.asked ?? now, left: Erased.allCases, boxes: begun.boxes)
      return await all(everything, isNoted: true)
    }
    getReady()
    return await onlyBoxes(begun)
  }

  /// The person has read `heldElsewhere` or `couldntCheck` and isn't told again.
  public func understood() {
    guard var told = note.read().value, told.isOnlyBox else { return }
    switch EraseResult(left: told.left, isNoteSafe: true, boxes: told.toTell).ending {
    case .heldElsewhere: told.boxes = told.boxes?.filter { $0.value != .elsewhere }
    case .couldntCheck: told.isTold = true
    case .done, .stillGoing: return
    }
    if told.open.isEmpty { note.delete() } else { note.write(told) }
  }

  /// Whatever becomes of the note now, it can only ever close the old boxes. It asks however long it
  /// takes: another iPhone may open one all that time, and once it's gone the server says so.
  private func onlyBoxes(_ begun: EraseNote) async -> EraseResult? {
    var now = begun
    // An earlier version only wrote down that a box was left. One set up here since isn't closed.
    if now.boxes == nil, let seen = await phone.boxes() { now.wait(for: seen) }
    let asked = Set(now.open.keys)
    if !asked.isEmpty {
      let answers = await phone.goOnClosing(asked)
      now.boxes = now.boxes?.filter { !asked.contains($0.key) || answers[$0.key] != nil }
      now.hear(answers)
    }
    // Friends is on here again with the only box there was, so nothing is left to tell.
    let isTakenBack = !asked.isEmpty && now.boxes?.isEmpty == true
    now.left = now.isKnown ? [] : [.box]
    if now != begun, note.write(now) != .saved { return result(of: now) }
    if now.isKnown {
      guard await phone.letGo() else {
        return EraseResult(left: [.box], isNoteSafe: true)
      }
      if now.open.isEmpty { note.delete() }
    }
    return isTakenBack || (!now.open.isEmpty && now.toTell.isEmpty) ? nil : result(of: now)
  }

  private func result(of note: EraseNote) -> EraseResult {
    EraseResult(left: note.left, isNoteSafe: true, boxes: note.toTell)
  }

  private func all(_ everything: EraseNote, isNoted: Bool) async -> EraseResult {
    var now = everything
    var isNoted = isNoted
    // Whether the note on the disk says all that `now` does.
    var isWritten = isNoted
    var left: Set<Erased> = []
    var isAsked = false
    for what in Erased.allCases {
      if what == .box {
        // Each number is written down before anyone is asked, and each answer before what it was asked
        // with goes.
        if let seen = await phone.boxes() {
          now.wait(for: seen)
          replace(with: now)
          let answers = await phone.close(Set(now.open.keys))
          isAsked = now.open.keys.allSatisfy { answers[$0] != nil }
          now.hear(answers)
          isWritten = false
        }
      } else if await !phone.erase(what) {
        left.insert(what)
      }
      // Erasing makes room for a note that had none.
      if !isWritten { isWritten = replace(with: now) }
      isNoted = isNoted || isWritten
    }
    left.subtract([.locks, .files, .keychain])
    left.formUnion(await phone.lookAgain())
    // Nobody could look, or a closing couldn't be begun, so it's all gone over again.
    if !isAsked { left.insert(.keychain) }
    if !now.isKnown { left.insert(.box) }
    now.left = Erased.allCases.filter(left.contains)
    // With nothing left to say there's no need of room for it.
    let isOver = now.left.isEmpty && now.open.isEmpty
    var isSafe = isOver || note.write(now) == .saved
    if isSafe, now.isKnown {
      if await !phone.letGo() {
        now.left.append(.box)
        isSafe = note.write(now) == .saved
      } else if isOver {
        isSafe = note.delete()
      }
    }
    return EraseResult(left: now.left, isNoteSafe: isSafe, boxes: now.toTell)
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
  @discardableResult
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
