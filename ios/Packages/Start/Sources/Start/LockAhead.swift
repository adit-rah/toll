import Foundation
import Promises
import SavedFiles
import Synchronization

/// The lock as the screens get it. What someone sets is answered by the lock's own rules at once, written
/// down, and then done by the lock behind them. What shuts or opens apps now is the lock's own to answer.
///
/// Everything asked of it is in one list, and only whoever wants out goes past that. The lock is always
/// told when something was tapped, however long ago, and knows what no longer counts by then.
///
/// Whatever changes it is also kept for a new iPhone.
final class LockAhead: LockPart {
  private struct State {
    var asks = Asks()
    /// What was last given to be written down.
    var kept: [LockAsked.One] = []
    /// The lock once all that was answered is done. Nil when nothing is: then it's asked itself.
    var ahead: (any LockInMind)?
    /// Counts the times the lock was read again after it moved.
    var looks = 0
    var isAtWork = false
    var idle: [CheckedContinuation<Void, Never>] = []
    var settings: Task<Void, Never>?
  }

  let lock: any StartingLock
  let phone: any StartingPhone
  let door: Door
  private let hears: LockHears
  private let threads: LockThreads
  private let note: LockNote
  private let state = Mutex(State())

  init(
    lock: any StartingLock, phone: any StartingPhone, door: Door, hears: LockHears,
    threads: LockThreads
  ) {
    (self.lock, self.phone, self.door, self.hears) = (lock, phone, door, hears)
    self.threads = threads
    note = LockNote(phone, door) { hears.changed() }
    lock.whenChanged { hears.changed() }
  }

  /// Something that was answered isn't done yet, so `status` is what it will be and not what it is.
  var isAhead: Bool { state.withLock { !$0.asks.answered.isEmpty } }
  /// What was answered and is neither done nor written down: it's gone if the app is closed now.
  var unsaved: [Asks.Ask] { note.hasFailed ? state.withLock { $0.asks.answered } : [] }
  func written() async { await note.written() }

  /// The list is written down with each change, and the lock begins on it if it isn't at it.
  private func change(_ body: (inout State) -> Void) {
    let begins = state.withLock { state in
      body(&state)
      if state.asks.kept != state.kept {
        state.kept = state.asks.kept
        note.write(state.kept)
      }
      guard !state.isAtWork, !state.asks.waiting.isEmpty else { return false }
      state.isAtWork = true
      return true
    }
    guard begins else { return }
    Task.detached(executorPreference: threads.lock, priority: .userInitiated) { [self] in
      await work()
    }
  }

  // MARK: Asking

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if let answer = take(command, at: now) { return answer }
    let tap = Tap.current
    // From here on it may take as long as it likes.
    tap?.pass()
    if command.goesFirst {
      let answer = await withTaskExecutorPreference(threads.wayOut) {
        await lock.send(command, at: now)
      }
      again(at: await hears.moment() ?? now)
      keepSettings()
      return answer
    }
    let rest = command.canFollow ? (tap?.rest ?? []).filter(\.canFollow) : []
    if !rest.isEmpty { tap?.whenOver { [self] in change { $0.asks.forgetNoted() } } }
    return await withCheckedContinuation { waits in
      change { state in
        state.asks.add(command, at: now, waits: waits)
        state.asks.note(rest, at: now)
      }
    }
  }

  /// The answer to what can be done behind whoever asked. Nil when the lock has to be waited for.
  func take(_ command: LockCommand, at now: Date) -> LockAnswer? {
    guard command.canFollow, !door.isShut else { return nil }
    while true {
      // The lock is read with nothing held. If someone was let out meanwhile, what was read says
      // that apps are still locked, so it's read once more.
      let looks = state.withLock { $0.looks }
      let mind = ahead ?? lock.mind(at: now)
      var answer: LockAnswer?
      var isOld = false
      change { state in
        isOld = state.looks != looks
        guard !isOld, let before = state.ahead ?? mind, let asked = before.after(command, at: now)
        else { return }
        if case .refused = asked.answer { return }
        guard asked.lock.status(at: now).holds(asSameAs: before.status(at: now)) else { return }
        answer = asked.answer
        // Such as "Turn it on" for a lock that is on, unless something older may still turn it off.
        if asked.lock.isJust(before, at: now), !state.asks.mayComeBefore(command) {
          return state.asks.wantsAnother(command)
        }
        state.asks.add(command, at: now)
        state.ahead = asked.lock
      }
      if !isOld { return answer }
    }
  }

  /// What the last opening answered and didn't get to do is asked again, as of when it was tapped. Each
  /// says how something is to be and not what to add, so one that was done after all changes nothing.
  func takeLeft() async {
    guard !state.withLock({ $0.asks.hasLeft }), let left = note.toTakeOver() else { return }
    change { state in
      state.asks.putFirst(left)
      state.kept = state.asks.kept
      if !left.isEmpty || note.hasOld { note.write(state.kept, takesOver: true) }
    }
    if !left.isEmpty, let now = await hears.moment() { again(at: now) }
  }

  // MARK: Doing

  private func work() async {
    while let first = oldest() {
      // Written down before it's done. If it can't be, it's done all the same.
      if first.isAnswered { await written() }
      guard let ask = state.withLock({ $0.asks.due.first }) else { continue }
      if ask.isLeft {
        change { $0.asks.begins(ask.id) }
        await written()
      }
      guard door.enter() else { return drop() }
      let answer = await lock.send(ask.command, at: ask.one.at)
      door.leave()
      guard !door.isShut else { return drop(with: answer, to: ask) }
      let now = await hears.moment() ?? ask.one.at
      ended(
        ask, lock.hasLost(ask.command, after: answer, at: now) ? answer.refusing(.notDone) : answer,
        at: now)
    }
  }

  /// The oldest. Nil once there's nothing more to do, and then whoever waits for that is let go.
  private func oldest() -> Asks.Ask? {
    let (first, idle) = state.withLock { state -> (Asks.Ask?, [CheckedContinuation<Void, Never>]) in
      if let first = state.asks.waiting.first { return (first, []) }
      state.isAtWork = false
      defer { state.idle = [] }
      return (nil, state.idle)
    }
    for one in idle { one.resume() }
    return first
  }

  private func end(of asks: [Asks.Ask], on mind: (any LockInMind)?, at now: Date)
    -> (any LockInMind)?
  {
    asks.reduce(mind) { $0?.after($1.command, at: now, asked: $1.one.at)?.lock ?? $0 }
  }

  private func ended(_ ask: Asks.Ask, _ answer: LockAnswer, at now: Date) {
    let goal = ahead
    let why: LockAnswer.Refusal? = if case .refused(let why, _) = answer { why } else { nil }
    // Whoever waited for an older one that's over with it hears how the lock is now.
    let over = again(at: now) { $0.ends(ask, why) }
    defer { for one in over { one.resume(returning: answer) } }
    if let why, ask.isAnswered { hears.refused(ask.command, ask.one.at) }
    guard !isAhead else { return }
    if ask.isAnswered {
      // Its timers may be refused without the lock saying no.
      if note.hasFailed || goal?.status(at: now).says(theSameAs: lock.status(at: now)) == false {
        hears.changed()
      }
      hears.caughtUp()
    }
    keepSettings()
  }

  /// The lock has moved on, so what was answered is put on top of how it is now. That's worked out before
  /// it's this one's turn, since a page may be asking. Gives back who needn't wait any more.
  @discardableResult
  private func again(at now: Date, _ body: (inout Asks) -> Void = { _ in })
    -> [CheckedContinuation<LockAnswer, Never>]
  {
    while true {
      var isSo = false
      let (before, looks) = state.withLock { ($0.asks, $0.looks) }
      var after = before
      body(&after)
      let answered = after.answered
      let mind = answered.isEmpty ? nil : end(of: answered, on: lock.mind(at: now), at: now)
      change { state in
        // Another may have read the lock since, and the newer reading is the one that stays.
        guard state.asks.version == before.version, state.looks == looks else { return }
        (state.asks, state.ahead, isSo) = (after, mind, true)
        state.looks += 1
      }
      let stay = Set(after.all.filter { $0.waits != nil }.map(\.id))
      if isSo { return before.all.filter { !stay.contains($0.id) }.compactMap(\.waits) }
    }
  }

  /// Everything is being deleted, and so is what was asked.
  private func drop(with answer: LockAnswer? = nil, to last: Asks.Ask? = nil) {
    let all = state.withLock { state in
      defer {
        state.asks.forgetAll()
        (state.kept, state.ahead) = ([], nil)
      }
      return state.asks.all
    }
    for ask in all {
      let its = ask.id == last?.id ? answer : nil
      ask.waits?.resume(returning: its ?? .refused(.notSetUp, lock.status(at: ask.one.at)))
    }
    _ = oldest()
  }

  /// The app is left, and may be closed while the lock is still at something. That's no crash.
  func isLeft() {
    change { $0.asks.begins(nil) }
    note.tryAgain()
  }
  /// The app is back. There may be room on the disk now, and the lock may take long to look.
  func isBack() { note.tryAgain() }

  /// Before iPhone may stop the app: all that was asked is done, and kept for a new iPhone.
  func settled() async {
    await withCheckedContinuation { waiting in
      let isIdle = state.withLock { state in
        if state.isAtWork { state.idle.append(waiting) }
        return !state.isAtWork
      }
      if isIdle { waiting.resume() }
    }
    await state.withLock { $0.settings }?.value
    await written()
  }

  /// Nobody waits for it, and one that hasn't begun does for all that came before it.
  private func keepSettings() {
    state.withLock { state in
      let before = state.settings
      before?.cancel()
      state.settings = Task.detached(executorPreference: threads.settings) { [self] in
        await before?.value
        // Let go meanwhile, so what would be kept is about to be deleted.
        guard !Task.isCancelled, door.enter() else { return }
        await phone.keepSettings(of: self)
        door.leave()
      }
    }
  }

  // MARK: Reading

  private var ahead: (any LockInMind)? { state.withLock { $0.ahead } }

  /// What was answered and then not done, as long as that's still so. What a page says of the newest of
  /// them says it for all that ended the same way.
  func undone(at now: Date) -> Undone? {
    let refused = state.withLock { $0.asks.refused }
    guard !refused.isEmpty else { return nil }
    let mind = ahead ?? lock.mind(at: now)
    let told = refused.map { ask in
      let isOld = ask.seen.map { now.timeIntervalSince($0) >= RefusalSaid.lasts } ?? false
      return (ask: ask, why: isOld ? nil : ask.one.undone(mind, over: lock, at: now))
    }
    let over = told.filter { $0.why == nil }.map(\.ask.id)
    if !over.isEmpty { change { $0.asks.forget(over) } }
    guard let last = told.last(where: { $0.why != nil }), let why = last.why else { return nil }
    return Undone(
      why: why, seen: last.ask.seen, asks: told.filter { $0.why == why }.map(\.ask))
  }
  /// A page has said it.
  func saw(_ undone: Undone, at now: Date) { change { $0.asks.said(undone.ids, at: now) } }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    let mind = ahead ?? lock.mind(at: now)
    return mind?.after(command, at: now)?.answer ?? lock.would(command, at: now)
  }
  func status(at now: Date) -> LockStatus { ahead?.status(at: now) ?? lock.status(at: now) }
  func look(at now: Date) async {
    await withTaskExecutorPreference(threads.lock) { await lock.look(at: now) }
    again(at: now)
  }
  func seen(_ places: [UUID: Bool], at now: Date) async {
    await withTaskExecutorPreference(threads.lock) { await lock.seen(places, at: now) }
    again(at: now)
  }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? {
    guard let ahead else { return lock.usual() }
    return ahead.notes.usual
  }
  func rules() -> NightRules { ahead?.notes.rules ?? lock.rules() }
  func daytime() -> [DaytimeLock] { ahead?.notes.daytime ?? lock.daytime() }
  func places() -> [SavedPlace] { ahead?.notes.places ?? lock.places() }
  func notes() -> LockNotes { ahead?.notes ?? lock.notes() }
}
