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

  /// Whether the next `goOn` may erase files. Until it's been, nobody may read or write one.
  public static func isUnfinished(in shared: URL?, disk: any Disk = PhoneDisk()) -> Bool {
    switch shared.flatMap({ SavedStore<EraseNote>(.erasing, in: $0, disk: disk) })?.read() {
    case .value(let note): !note.isOnlyLeftovers
    case .shut: true
    case .nothing, .newer, .part, .unreadable, nil: false
    }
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
    // A broken note may be about what's been set up since, so it erases nothing.
    case .nothing, .newer, .part, .unreadable:
      getReady()
      return nil
    }
    let asked = begun.asked ?? now
    guard begun.isOnlyLeftovers else {
      return await all(EraseNote(asked: asked, left: Erased.allCases))
    }
    getReady()
    if begun.isOnlyBox { return await onlyBoxes(begun) }
    var left: [Erased] = []
    var answers: [String: BoxAnswer]? = [:]
    for what in begun.left {
      let isGone: Bool
      if what == .box {
        answers = await phone.goOnClosing()
        isGone = answers?.values.allSatisfy { $0 == .closed } == true
      } else if let names = begun.names?[what.rawValue] {
        isGone = await eraseNamed(what, names)
      } else {
        isGone = await phone.erase(what)
      }
      if !isGone { left.append(what) }
    }
    var after = begun
    after.left = left
    let boxes =
      left.contains(.box) ? answers.map { $0.values.filter { $0 != .closed } } ?? [.waiting] : []
    let result = EraseResult(left: left, isNoteSafe: true, boxes: boxes)
    after.telling = result.telling
    // However this goes, the note can only ever reach what was left.
    if left.isEmpty {
      note.delete()
    } else if after != begun {
      note.write(after)
    }
    return result
  }

  /// The person has read `heldElsewhere` or `couldntCheck` and isn't told again. It's still asked about
  /// for as long as a box may be open.
  public func understood() {
    guard var now = note.read().value, now.isOnlyBox, let read = now.telling else { return }
    now.telling = nil
    now.told = (now.told ?? []) + [read]
    note.write(now)
  }

  /// Whatever becomes of the note now, only a box that's written down to be closed ever is. It asks
  /// however long it takes: another iPhone may open one all that time, and once it's gone the server
  /// says so.
  private func onlyBoxes(_ begun: EraseNote) async -> EraseResult? {
    let answers = await phone.goOnClosing()
    if let answers, answers.values.allSatisfy({ $0 == .closed }) {
      note.delete()
      // None at all: closed and said so before, or used here again.
      return answers.isEmpty ? nil : EraseResult(left: [], isNoteSafe: true)
    }
    let news = begun.news(answers.map { Array($0.values) } ?? [.waiting])
    let result = EraseResult(left: [.box], isNoteSafe: true, boxes: news)
    var now = begun
    now.telling = result.telling
    if now != begun { note.write(now) }
    return news.isEmpty ? nil : result
  }

  /// Those of the noted ones that are still there. Gone ones aren't asked for again, so a note that
  /// couldn't be shortened does nothing twice.
  private func eraseNamed(_ what: Erased, _ names: [String]) async -> Bool {
    guard let there = await phone.names(of: what) else { return false }
    let still = names.filter(Set(there).contains)
    guard !still.isEmpty else { return true }
    return await phone.erase(what, named: still)
  }

  private func all(_ everything: EraseNote) async -> EraseResult {
    var left: Set<Erased> = []
    var answers: [String: BoxAnswer]?
    for what in Erased.allCases {
      if what == .box {
        answers = await phone.deleteBoxes()
      } else if await !phone.erase(what) {
        left.insert(what)
      }
    }
    left.subtract([.locks, .files, .keychain])
    left.formUnion(await phone.lookAgain())
    // Nobody could look, so it's all gone over again.
    if answers == nil { left.formUnion([.box, .keychain]) }
    let boxes = (answers ?? [:]).values.filter { $0 != .closed }
    if !boxes.isEmpty { left.insert(.box) }
    let rest = Erased.allCases.filter(left.contains)
    // Nothing can have been set up yet, so whatever is there now is from before.
    var names: [String: [String]] = [:]
    for what in rest where what.isNamed { names[what.rawValue] = await phone.names(of: what) }
    var last = EraseNote(asked: everything.asked, left: rest, names: names.isEmpty ? nil : names)
    last.telling = EraseResult(left: rest, isNoteSafe: true, boxes: boxes).telling
    let isSafe = rest.isEmpty ? note.delete() : note.write(last) == .saved
    return EraseResult(left: rest, isNoteSafe: isSafe, isNamed: last.isNamed, boxes: boxes)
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
