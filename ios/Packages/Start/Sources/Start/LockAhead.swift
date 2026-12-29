import Foundation
import Promises
import SavedFiles
import Synchronization

/// The lock as the screens get it. What someone sets is answered by the lock's own rules at once, written
/// down, and then done by the lock behind them. What shuts or opens apps now is the lock's own to answer.
///
/// The time something was tapped only says whether it still counts. The lock is always given the time at
/// which it's asked: with an older one it would think that the clock went back.
///
/// Whatever changes it is also kept for a new iPhone.
final class LockAhead: LockPart {
  private struct Waiting {
    let id: Int
    var one: LockAsked.One
    var command: LockCommand { one.command }
  }
  private struct State {
    /// Asked, answered, and not done yet.
    var waiting: [Waiting] = []
    var last = 0
    /// The lock once all of `waiting` is done. Nil when nothing waits: then it's asked itself.
    var ahead: (any LockInMind)?
    var isAtWork = false
    var idle: [CheckedContinuation<Void, Never>] = []
    /// Asked by someone who's waiting for the lock itself. They ask it, and it's only noted here in case
    /// the app is closed first.
    var noted: [Waiting] = []
    /// The one from the opening before that the lock is at now.
    var begun: Int?
    var undone: Undone?
    var settings: Task<Void, Never>?

    mutating func wait(for one: LockAsked.One) -> Waiting {
      last += 1
      return Waiting(id: last, one: one)
    }
    mutating func isUndone(_ one: LockAsked.One, _ why: LockAnswer.Refusal?) {
      last += 1
      undone = Undone(one, why, id: last)
    }
    /// If the app ends while the lock is at one of these, that one may be what ended it.
    var toWrite: [LockAsked.One] {
      (waiting + noted).sorted { $0.id < $1.id }.map { waiting in
        var one = waiting.one
        if waiting.id == begun { one.tries = (one.tries ?? 0) + 1 }
        return one
      }
    }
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
    (self.threads, note) = (threads, LockNote(phone, door))
    lock.whenChanged { hears.changed() }
  }

  /// Something that was answered isn't done yet, so `status` is what it will be and not what it is.
  var isAhead: Bool { state.withLock { !$0.waiting.isEmpty } }
  func written() async { await note.written() }

  // MARK: Asking

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    state.withLock { $0.undone.isAskedAgain(by: command) }
    if let answer = take(command, at: now) { return answer }
    let isFirst = command.goesFirst
    let noted = isFirst ? [] : noted(command, at: now)
    // From here on it may take as long as it likes.
    Tap.current?.pass()
    if !isFirst { await idle() }
    let now = isFirst ? now : await hears.moment()?.now ?? now
    let answer = await withTaskExecutorPreference(isFirst ? threads.wayOut : threads.lock) {
      await lock.send(command, at: now)
    }
    forget(noted.prefix(1))
    again(at: now)
    keepSettings()
    return answer
  }

  /// Writes down what the lock is being asked, and whatever else the same tap is about to ask of it.
  private func noted(_ command: LockCommand, at now: Date) -> [Int] {
    let tap = Tap.current
    let all = ([command] + (tap?.rest ?? [])).filter(\.canFollow)
    guard command.canFollow, !door.isShut else { return [] }
    let status = status(at: now)
    let ids = state.withLock { state in
      let new = all.map { state.wait(for: .init($0, at: now, night: $0.night(status))) }
      state.noted += new
      note.write(state.toWrite)
      return new.map(\.id)
    }
    // The others ask for themselves in a moment. Until they have, this is all there is of them.
    if let tap, ids.count > 1 { tap.whenOver { [self] in forget(ids.dropFirst()) } }
    return ids
  }
  private func forget(_ ids: ArraySlice<Int>) {
    guard !ids.isEmpty else { return }
    state.withLock { state in
      state.noted.removeAll { ids.contains($0.id) }
      note.write(state.toWrite)
    }
  }

  /// The answer to what can be done behind whoever asked. Nil when the lock has to be waited for.
  func take(_ command: LockCommand, at now: Date) -> LockAnswer? {
    guard command.canFollow, !door.isShut else { return nil }
    let mind = ahead ?? inMind(at: now)
    let (answer, begins) = state.withLock { state -> (LockAnswer?, Bool) in
      guard let before = state.ahead ?? mind, let asked = before.after(command, at: now)
      else { return (nil, false) }
      if case .refused = asked.answer { return (nil, false) }
      guard asked.lock.status(at: now).holds(asSameAs: before.status(at: now)) else {
        return (nil, false)
      }
      // Such as "Turn it on" for a lock that is on.
      if asked.lock.isJust(before, at: now) { return (asked.answer, false) }
      let night = command.night(before.status(at: now))
      state.waiting.append(state.wait(for: .init(command, at: now, night: night)))
      state.ahead = asked.lock
      // Now, and not when the lock has done what it's at: that may be never.
      note.write(state.toWrite)
      defer { state.isAtWork = true }
      return (asked.answer, !state.isAtWork)
    }
    if begins { begin() }
    return answer
  }

  /// What the last opening answered and didn't get to do is asked again, as if it was tapped now. Each
  /// says how something is to be and not what to add, so one that was done after all changes nothing.
  func takeLeft() async {
    let left = note.left()
    guard !left.isEmpty, let (now, calendar) = await hears.moment() else { return }
    let (usual, next) = (lock.usual(), lock.status(at: now).span)
    let due = left.map { one in
      var one = one
      one.night = one.night ?? one.command.night(at: one.at, usual, calendar)
      return one
    }.filter { $0.isStillAbout(now, next: next, calendar) }
    let begins = state.withLock { state in
      let newer = state.waiting + state.noted
      let good = due.filter { one in
        // It ended the app before, or iPhone did while it was at it. They're told.
        if one.isGivenUp { state.isUndone(one, nil) }
        return !one.isGivenUp && !newer.contains { $0.command.isAboutTheSame(as: one.command) }
      }
      state.waiting =
        good.enumerated().map { Waiting(id: $0.offset - good.count, one: $0.element) }
        + state.waiting
      note.write(state.toWrite, takesOver: true)
      guard !state.waiting.isEmpty else { return false }
      defer { state.isAtWork = true }
      return !state.isAtWork
    }
    again(at: now)
    if begins { begin() }
  }

  /// Nil when the lock says something its book alone doesn't, such as that its files are gone.
  private func inMind(at now: Date) -> (any LockInMind)? {
    lock.inMind().flatMap { $0.status(at: now) == lock.status(at: now) ? $0 : nil }
  }

  // MARK: Doing

  private func begin() {
    Task.detached(executorPreference: threads.lock, priority: .userInitiated) { [self] in
      await work()
    }
  }

  private func work() async {
    while next() != nil {
      // Written down first. If it can't be, it's done all the same.
      await written()
      guard let (all, goal) = next(), let tapped = all.last?.one.at else { return }
      let moment = await hears.moment()
      let now = moment?.now ?? tapped
      // One tap asks for several things, and all of them are one change to the lock.
      let some = fewer(all, at: now)
      guard let refused = await send(some, at: now, moment?.calendar) else { return drop() }
      // What a refused one would have replaced is asked for after all.
      if let end = refused.max(), some.count < all.count {
        let ids = Set(some.map(\.id))
        let left = all.filter { $0.id < end && !ids.contains($0.id) }
        guard await send(left, at: now, moment?.calendar) != nil else { return drop() }
      }
      let isOver = again(without: Set(all.map(\.id)), at: now)
      // Its timers may be refused without the lock saying no.
      if let goal, !lock.status(at: now).says(theSameAs: goal.status(at: now)) { hears.changed() }
      if isOver { hears.caughtUp() }
      keepSettings()
    }
  }

  /// Which of them the lock wouldn't do. Nil when everything is being deleted.
  private func send(_ some: [Waiting], at now: Date, _ calendar: Calendar?) async -> [Int]? {
    var refused: [Int] = []
    for waiting in some {
      let one = waiting.one
      // The night may have gone by while the lock was stuck.
      if let calendar, !one.isStillAbout(now, next: lock.status(at: now).span, calendar) {
        continue
      }
      if waiting.id < 0 {
        begins(waiting.id)
        await written()
      }
      guard door.enter() else { return nil }
      let answer = await lock.send(one.command, at: now)
      door.leave()
      guard !door.isShut else { return nil }
      begins(nil)
      guard case .refused(let why, _) = answer else { continue }
      refused.append(waiting.id)
      state.withLock { $0.isUndone(one, why) }
      hears.refused(one.command, one.at)
    }
    return refused
  }

  /// Only what the opening before left behind is counted. Anything else is new, and has ended nothing.
  private func begins(_ id: Int?) {
    state.withLock { state in
      guard state.begun != id else { return }
      state.begun = id
      if id != nil { note.write(state.toWrite) }
    }
  }
  /// The app is left, and may be closed while the lock is still at it. That's no crash.
  func isLeft() {
    state.withLock { state in
      guard state.begun != nil else { return }
      state.begun = nil
      note.write(state.toWrite)
    }
  }

  /// What waits, and the lock once that's done. Nil once there's nothing more to do, and then whoever waits
  /// for that is let go.
  private func next() -> (all: [Waiting], goal: (any LockInMind)?)? {
    let (all, goal, idle) = state.withLock {
      state -> ([Waiting], (any LockInMind)?, [CheckedContinuation<Void, Never>]) in
      guard state.waiting.isEmpty else { return (state.waiting, state.ahead, []) }
      state.isAtWork = false
      defer { state.idle = [] }
      return ([], nil, state.idle)
    }
    for one in idle { one.resume() }
    return all.isEmpty ? nil : (all, goal)
  }

  /// Everything is being deleted, and so is what was asked.
  private func drop() {
    state.withLock { state in
      (state.waiting, state.noted, state.ahead, state.undone) = ([], [], nil, nil)
    }
    _ = next()
  }

  /// The lock has moved on, so what waits is put on top of how it is now. That's worked out before it's
  /// this one's turn, since a page may be asking. True when nothing waits.
  @discardableResult
  private func again(without done: Set<Int> = [], at now: Date) -> Bool {
    while true {
      let left = state.withLock { $0.waiting.filter { !done.contains($0.id) } }
      let new =
        left.isEmpty
        ? nil
        : left.reduce(inMind(at: now)) { mind, one in
          mind?.after(one.command, at: now)?.lock ?? mind
        }
      let isSo = state.withLock { state in
        guard state.waiting.filter({ !done.contains($0.id) }).map(\.id) == left.map(\.id) else {
          return false
        }
        (state.waiting, state.ahead) = (left, new)
        if !done.isEmpty { note.write(state.toWrite) }
        return true
      }
      if isSo { return left.isEmpty }
    }
  }

  /// Several changes to one thing are one: any that make no difference to how it ends are left out.
  private func fewer(_ all: [Waiting], at now: Date) -> [Waiting] {
    guard all.count > 1, let mind = lock.inMind() else { return all }
    func end(_ some: [Waiting]) -> (any LockInMind)? {
      some.reduce(Optional(mind)) { $0?.after($1.command, at: now)?.lock }
    }
    guard let goal = end(all) else { return all }
    var left = all
    for one in all where left.count > 1 {
      let without = left.filter { $0.id != one.id }
      if end(without)?.isSame(as: goal) == true { left = without }
    }
    return left
  }

  /// For whoever needs the lock itself to have done all that was asked.
  private func idle() async {
    await withCheckedContinuation { waiting in
      let isIdle = state.withLock { state in
        if !state.isAtWork { return true }
        state.idle.append(waiting)
        return false
      }
      if isIdle { waiting.resume() }
    }
  }

  /// Before iPhone may stop the app: all that was asked is done, and kept for a new iPhone.
  func settled() async {
    await idle()
    await state.withLock { $0.settings }?.value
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

  /// The last thing that was answered and isn't done, as long as that's still so.
  func undone(at now: Date, in calendar: Calendar) -> Undone? {
    guard let one = state.withLock({ $0.undone }) else { return nil }
    if let told = one.told(ahead ?? inMind(at: now), over: lock, at: now, in: calendar) {
      return told
    }
    state.withLock { if $0.undone?.id == one.id { $0.undone = nil } }
    return nil
  }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    let mind = ahead ?? inMind(at: now)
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
