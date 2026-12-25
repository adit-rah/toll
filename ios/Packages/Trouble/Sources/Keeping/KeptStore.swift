import Foundation
import SavedFiles
import Synchronization

/// One saved file whose changes survive not being saved. A save that fails is kept in memory at once,
/// and beside the file when that can be written. It's tried again with the next save and whenever
/// `Waiting` says so. Whoever reads meanwhile gets the newest, and whoever writes is told it isn't on
/// the disk.
public final class KeptStore<Value: Codable & Sendable & Equatable>: Sendable {
  public typealias Store = SavedStore<Value>

  private struct Held {
    /// Nil inside when there was no file. Nil when nobody could look.
    var was: Value??
    var now: Value
  }
  private struct State {
    /// The file as whoever uses this knows it, once it's been read whole or written. What another
    /// program added since isn't in it, so it's never taken for something they took out.
    var known: Value??
    var held: Held?
    var last = (wrote: Store.Wrote.notNow, at: Date.distantPast)
    var hasTakenUp = false
    /// Something is on the disk beside the file.
    var isBeside = false
  }

  private let store: Store
  /// The one `store` writes to.
  private let disk: NotingDisk
  private let beside: SavedStore<WaitingSave>
  private let format: Format<Value>
  private let join: Join<Value>
  private let clock: @Sendable () -> Date
  private let state = Mutex(State())
  private let isOpen = Mutex(true)
  /// Apart from the rest, so that asking never waits for the disk.
  private let missing = Mutex<Unsaved?>(nil)
  private let broken = Mutex<Lost?>(nil)

  /// Saving the same thing again is left for this long after it failed: the plan asks at every look.
  private static var pause: TimeInterval { 5 }

  init?(
    _ saved: Saved, beside: Saved, in folder: URL, format: Format<Value>, join: Join<Value>,
    disk: any Disk, clock: @escaping @Sendable () -> Date
  ) {
    let noting = NotingDisk(disk)
    guard let store = Store(saved, in: folder, format: format, disk: noting),
      let beside = SavedStore<WaitingSave>(beside, in: folder, disk: disk)
    else { return nil }
    self.store = store
    self.disk = noting
    self.beside = beside
    self.format = format
    self.join = join
    self.clock = clock
  }

  public func read() -> Store.Reading {
    guard canUse else { return .shut }
    return state.withLock { state in
      retry(&state)
      if let held = state.held { return .value(held.now) }
      let found = store.read()
      note(found, in: &state)
      return found
    }
  }

  /// The newest wins: it takes the place of one that's waiting.
  @discardableResult
  public func write(_ value: Value) -> Store.Wrote {
    guard canUse else { return .notNow }
    return state.withLock { state in
      takeUp(&state)
      if let held = state.held {
        if held.now == value, isTooSoon(state) { return state.last.wrote }
        state.held?.now = value
      } else {
        if state.known == nil { note(store.read(), in: &state) }
        state.held = Held(was: state.known, now: value)
      }
      return save(&state, isNew: true)
    }
  }

  /// Also what's waiting: someone wants it gone.
  public func delete() {
    guard canUse else { return }
    state.withLock { state in
      state.held = nil
      missing.withLock { $0 = nil }
      state.hasTakenUp = true
      state.isBeside = !beside.delete()
      state.known = store.delete() ? .some(nil) : nil
    }
  }

  /// The older copies beside it, and an older change that's waiting. The newest one stays.
  public func deleteCopies() {
    guard canUse else { return }
    state.withLock { state in
      store.deleteCopies()
      guard state.isBeside else { return }
      state.isBeside = !beside.delete()
      if let held = state.held { keepBeside(held, in: &state) }
    }
  }

  private var canUse: Bool { isOpen.withLock { $0 } }

  // MARK: Saving

  private func note(_ found: Store.Reading, in state: inout State) {
    switch found {
    case .part, .unreadable:
      let lost = Lost(file: store.saved.file.id, at: clock())
      // The first time is when it was noticed. Reading it again isn't losing it again.
      broken.withLock { $0 = $0 ?? lost }
    case .value, .nothing, .shut, .newer: break
    }
    state.known =
      switch found {
      case .value(let value): .some(value)
      case .nothing: .some(nil)
      // Read again next time. A part of it isn't what the file has.
      case .part, .shut, .newer, .unreadable: nil
      }
  }

  private func isTooSoon(_ state: State) -> Bool {
    abs(clock().timeIntervalSince(state.last.at)) < Self.pause
  }

  /// What an earlier opening of the app couldn't save.
  private func takeUp(_ state: inout State) {
    guard !state.hasTakenUp else { return }
    guard state.held == nil else {
      state.hasTakenUp = true
      return
    }
    let found = beside.read()
    if case .shut = found {
      // Whatever comes meanwhile is newer than what's in there, and takes it away when it's saved.
      state.isBeside = true
      return
    }
    state.hasTakenUp = true
    if case .nothing = found { return }
    state.isBeside = true
    guard case .value(let kept) = found, let now = format.whole(kept.now) else {
      state.isBeside = !beside.delete()
      return
    }
    let was = kept.was.map(format.whole)
    // It was there and can't be read any more, so nobody can say that the file is as it was.
    if case .some(.none) = was {
      state.isBeside = !beside.delete()
      return
    }
    state.held = Held(was: .some(was ?? nil), now: now)
  }

  private func retry(_ state: inout State) {
    takeUp(&state)
    if state.held == nil, state.isBeside { state.isBeside = !beside.delete() }
    guard state.held != nil, !isTooSoon(state) else { return }
    _ = save(&state, isNew: false)
  }

  /// `isNew` when someone has just changed it. Then it's never out of date.
  private func save(_ state: inout State, isNew: Bool) -> Store.Wrote {
    guard let held = state.held else { return .saved }
    let wrote: Store.Wrote
    if !join.isOnlyWriter {
      wrote = store.change { file in
        var there = file
        // A file nobody can read isn't one that was deleted. The store keeps it aside.
        if there == nil, case .unreadable = store.read() { there = held.was ?? held.now }
        file = join.put(held.was ?? there, held.now, there) ?? there
      }
    } else if isNew || isStillDue(held) {
      wrote = store.write(held.now)
    } else {
      done(in: &state)
      return .saved
    }
    state.last = (wrote, clock())
    switch wrote {
    case .saved:
      done(in: &state)
      state.known = .some(held.now)
    // Only that version may change the file, so nothing waits for it.
    case .newer: done(in: &state)
    case .notNow, .failed:
      note(wrote, at: state.last.at)
      keepBeside(held, in: &state)
    }
    return wrote
  }

  /// Whether the file is as it was when this couldn't be saved.
  private func isStillDue(_ held: Held) -> Bool {
    let there: Value?
    switch store.read() {
    case .value(let value), .part(let value, _): there = value
    case .nothing: there = nil
    // Nobody can tell now, or the store keeps aside what nobody can read.
    case .shut, .newer, .unreadable: return true
    }
    return there != held.now && join.put(held.was ?? there, held.now, there) != nil
  }

  private func note(_ wrote: Store.Wrote, at now: Date) {
    let error = disk.takeError()
    let file = store.saved.file.id
    missing.withLock {
      $0 = Unsaved(
        file: file, since: $0?.since ?? now, last: now, tries: ($0?.tries ?? 0) + 1,
        error: wrote == .failed ? error : nil)
    }
  }

  private func done(in state: inout State) {
    state.held = nil
    state.known = nil
    missing.withLock { $0 = nil }
    if state.isBeside { state.isBeside = !beside.delete() }
  }

  private func keepBeside(_ held: Held, in state: inout State) {
    // Without knowing what the file had, nobody could tell later whether this is out of date.
    guard canUse, let was = held.was, let now = try? format.data(of: held.now) else { return }
    let kept = WaitingSave(was: was.flatMap { try? format.data(of: $0) }, now: now)
    if beside.write(kept) == .saved {
      state.isBeside = true
      return
    }
    // On a locked phone the older one can't be opened, and on a full one it's in the way. It's out of
    // date whether this one fits or not.
    guard state.isBeside else { return }
    state.isBeside = !beside.delete()
    if beside.write(kept) == .saved { state.isBeside = true }
  }
}

extension KeptStore: Retried {
  var id: Saved.ID { store.saved.id }

  func tryAgain() {
    guard canUse else { return }
    state.withLock { state in
      state.last.at = .distantPast
      retry(&state)
    }
  }

  func lost() -> Lost? { broken.withLock { $0 } }
  func unsaved() -> Unsaved? { missing.withLock { $0 } }

  /// Doesn't wait for a save that's stuck. What it held can't be reached any more.
  func shut() {
    isOpen.withLock { $0 = false }
    missing.withLock { $0 = nil }
    _ = state.withLockIfAvailable { $0 = State() }
  }
}
