import Foundation
import SavedFiles
import Synchronization

/// One saved file whose changes survive not being saved. A save that fails is kept in memory at once,
/// and beside the file when that can be written. It's tried again with the next save and whenever
/// `Waiting` says so. Whoever reads meanwhile gets the newest, and whoever writes is told it isn't on
/// the disk.
public final class KeptStore<Value: Codable & Sendable & Equatable>: Sendable {
  public typealias Store = SavedStore<Value>

  typealias State = KeptState<Value>

  let store: Store
  /// The one `store` writes to.
  private let disk: NotingDisk
  private let beside: SavedStore<WaitingSave>
  let join: Join<Value>
  private let clock: @Sendable () -> Date
  let state = Mutex(State())
  let door: Door
  /// Apart from the rest, so that asking never waits for the disk.
  let missing = Mutex<Unsaved?>(nil)
  let broken = Mutex<Lost?>(nil)

  /// Saving the same thing again is left for this long after it failed: the plan asks at every look.
  private static var pause: TimeInterval { 5 }

  init(
    _ store: Store, beside: SavedStore<WaitingSave>, join: Join<Value>, door: Door,
    clock: @escaping @Sendable () -> Date
  ) {
    // The store only says that saving failed. Its disk hears why.
    let noting = NotingDisk(DoorDisk(store.disk, door: door))
    self.store = store.on(noting)
    self.disk = noting
    self.beside = beside.on(DoorDisk(beside.disk, door: door))
    self.join = join
    self.door = door
    self.clock = clock
  }

  public func read() -> Store.Reading {
    use(or: .shut) { state in
      retry(&state)
      // What was said over a file nobody has seen isn't what's in it.
      if state.isHeldUnseen { return .shut }
      let found = state.held.map { .value($0.now) } ?? store.read()
      if state.held == nil { note(found, in: &state) }
      see(found, in: &state)
      return found
    }
  }

  /// The newest wins: it takes the place of one that's waiting. What whoever writes couldn't see stays.
  @discardableResult
  public func write(_ value: Value) -> Store.Wrote {
    use(or: .notNow) { state in
      takeUp(&state)
      return change(to: value, in: &state)
    }
  }

  func change(to value: Value, in state: inout State) -> Store.Wrote {
    open(&state)
    if state.held == nil, state.known.value == nil { note(store.read(), in: &state) }
    return put(whole(value, in: &state), in: &state)
  }

  /// On top of what waits, if anything does.
  @discardableResult
  public func change(_ body: (inout Value?) -> Void) -> Store.Wrote {
    use(or: .notNow) { state in
      takeUp(&state)
      open(&state)
      var value = state.held?.now
      if value == nil {
        let found = store.read()
        note(found, in: &state)
        switch found {
        case .shut: return .notNow
        case .newer: return .newer
        case .value, .part, .nothing, .unreadable: value = found.value
        }
      }
      body(&value)
      state.seen = .this(value)
      return value.map { put($0, in: &state) } ?? .saved
    }
  }

  private func put(_ value: Value, in state: inout State) -> Store.Wrote {
    if let held = state.held {
      if held.now == value, isTooSoon(state) { return state.last.wrote }
      state.held?.now = value
    } else {
      state.held = .init(was: state.known, now: value)
    }
    return save(&state, isNew: true)
  }

  /// A file in an older shape, written again in today's. What waits is newer than any of it.
  public func reshape() -> Went {
    use(or: .notNow) { state in
      takeUp(&state)
      return state.held == nil ? store.reshape() : .notNow
    }
  }

  /// Also what's waiting: someone wants it gone. False when some of it is still there.
  @discardableResult
  public func delete() -> Bool {
    use(or: false) { state in
      state.held = nil
      missing.withLock { $0 = nil }
      state.hasTakenUp = true
      state.beside = beside.delete() ? .nothing : .ours
      state.known = store.delete() ? .this(nil) : .unseen
      state.seen = .this(nil)
      if case (.nothing, .this) = (state.beside, state.known) { return true }
      return false
    }
  }

  /// The older copies beside it, and an older change that's waiting. The newest one stays, if it can be
  /// written again without the older.
  public func deleteCopies() {
    use(or: ()) { state in
      store.deleteCopies()
      takeUp(&state)
      if let held = state.held, keepBeside(held, in: &state) { return }
      if beside.delete() { (state.beside, state.hasTakenUp) = (.nothing, true) }
    }
  }

  /// Asked again once it's this one's turn: "Delete everything" may have come while it waited.
  func use<T: Sendable>(or shut: T, _ body: (inout State) -> T) -> T {
    guard door.isOpen else { return shut }
    return state.withLock { state in door.isOpen ? body(&state) : shut }
  }

  // MARK: Saving

  func note(_ found: Store.Reading, in state: inout State) {
    switch found {
    case .part, .unreadable:
      let lost = Lost(file: store.saved.file.id, at: clock())
      // The first time is when it was noticed. Reading it again isn't losing it again.
      broken.withLock { $0 = $0 ?? lost }
    case .value, .nothing, .shut, .newer: break
    }
    // One that can't be opened now is still the one they know.
    if case .shut = found { return }
    state.known = Had(found)
  }

  private func isTooSoon(_ state: State) -> Bool {
    abs(clock().timeIntervalSince(state.last.at)) < Self.pause
  }

  /// What an earlier opening of the app couldn't save.
  private func takeUp(_ state: inout State) {
    guard !state.hasTakenUp else { return }
    let found = beside.read()
    if case .shut = found {
      state.beside = .shut
      return
    }
    state.hasTakenUp = true
    switch found {
    case .nothing: state.beside = .nothing
    case .newer: state.beside = .newer
    case .value(let kept) where store.isNewer(kept.now) || kept.was.map(store.isNewer) == true:
      state.beside = .newer
    default:
      state.beside = .ours
      // Whatever has come since is newer, and takes it away when it's saved.
      guard state.held == nil || state.isHeldUnseen else { return }
      guard !state.isLeftOutOfDate, let kept = found.value, let held = held(from: kept) else {
        return dropBeside(&state)
      }
      state.held = putOnTop(of: held, state.held?.now)
    }
    open(&state)
  }

  private func held(from kept: WaitingSave) -> State.Held? {
    guard let now = store.whole(kept.now) else { return nil }
    if kept.isUnseen == true { return .init(was: .unseen, now: now) }
    guard let was = kept.was else { return .init(was: .this(nil), now: now) }
    if was.isEmpty { return .init(was: .broken, now: now) }
    // It was there and can't be read any more, so nobody can say that the file is as it was.
    return store.whole(was).map { .init(was: .this($0), now: now) }
  }

  /// Once it's saved, or out of date. Only what's this version's own.
  private func dropBeside(_ state: inout State) {
    switch state.beside {
    case .nothing, .newer: break
    case .ours: if beside.delete() { state.beside = .nothing }
    case .shut: state.isLeftOutOfDate = true
    }
  }

  func retry(_ state: inout State) {
    takeUp(&state)
    open(&state)
    guard state.held != nil else {
      if case .ours = state.beside { dropBeside(&state) }
      return
    }
    guard !isTooSoon(state) else { return }
    _ = save(&state, isNew: false)
  }

  /// `isNew` when someone has just changed it. Then it's never out of date.
  private func save(_ state: inout State, isNew: Bool) -> Store.Wrote {
    open(&state)
    guard let held = state.held else { return .saved }
    let wrote: Store.Wrote
    if case .unseen = held.was {
      if case .newer = store.read() { wrote = .newer } else { wrote = .notNow }
    } else if !join.isOnlyWriter {
      wrote = store.change { file in
        var there = file
        if there == nil {
          // A file nobody can read isn't one that was deleted. The store keeps it aside.
          if case .unreadable = store.read() {
            there = held.was.value ?? held.now
          } else if case .broken = held.was, !isNew {
            return
          }
        }
        file = join.joined(held.was.value ?? there, held.now, there) ?? there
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
      state.known = .this(held.now)
    // Only that version may change the file, so nothing waits for it.
    case .newer: done(in: &state)
    case .notNow, .failed:
      note(wrote, at: state.last.at)
      keepBeside(held, in: &state)
    }
    return wrote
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
    state.known = .unseen
    missing.withLock { $0 = nil }
    dropBeside(&state)
  }

  /// The one that's there already stays until this one is safely in its place: on a full disk an older
  /// change is better than none. True when this one is there.
  @discardableResult
  private func keepBeside(_ held: State.Held, in state: inout State) -> Bool {
    switch state.beside {
    case .nothing, .ours: break
    // Not to be written over by someone who can't tell whose it is.
    case .shut, .newer: return false
    }
    guard let now = try? store.data(of: held.now) else { return false }
    let was: Data?
    var isUnseen: Bool?
    switch held.was {
    case .unseen: (was, isUnseen) = (nil, true)
    case .broken: was = Data()
    case .this(nil): was = nil
    case .this(let value?):
      guard let data = try? store.data(of: value) else { return false }
      was = data
    }
    guard beside.overwrite(WaitingSave(was: was, now: now, isUnseen: isUnseen)) == .saved else {
      return false
    }
    state.beside = .ours
    return true
  }
}
