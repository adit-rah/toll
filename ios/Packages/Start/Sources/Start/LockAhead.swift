import Foundation
import Promises
import SavedFiles
import Synchronization

/// The lock as the screens get it. What someone sets is answered by the lock's own rules at once, written
/// down, and then done by the lock behind them. What shuts or opens apps now is the lock's own to answer.
///
/// Whatever changes it is also kept for a new iPhone.
final class LockAhead: LockPart {
  private struct Waiting {
    let id: Int
    let command: LockCommand
    let at: Date
    /// The night it's for.
    var night: Span?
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
    /// Counts what's to be in the file, and what is.
    var asked = 0
    var written = 0
    var isWriting = false
    var unwritten: [(count: Int, waiting: CheckedContinuation<Void, Never>)] = []
    var settings: Task<Void, Never>?

    mutating func wait(for command: LockCommand, at: Date, night: Span?) -> Waiting {
      last += 1
      return Waiting(id: last, command: command, at: at, night: night)
    }
  }

  let lock: any StartingLock
  let phone: any StartingPhone
  let door: Door
  private let hears: LockHears
  private let state = Mutex(State())
  /// A thread of its own, so that nobody who waits for the lock keeps a tap from being written down.
  private let pen = DispatchQueue(label: "asked of the lock", qos: .userInitiated)

  init(lock: any StartingLock, phone: any StartingPhone, door: Door, hears: LockHears) {
    (self.lock, self.phone, self.door, self.hears) = (lock, phone, door, hears)
    lock.whenChanged { hears.changed() }
  }

  /// Something that was answered isn't done yet, so `status` is what it will be and not what it is.
  var isAhead: Bool { state.withLock { !$0.waiting.isEmpty } }

  // MARK: Asking

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if let answer = take(command, at: now) { return answer }
    let noted = command.goesFirst ? [] : note(command, at: now)
    // From here on it may take as long as it likes.
    Tap.current?.pass()
    if !command.goesFirst { await idle() }
    let answer = await lock.send(command, at: now)
    forget(noted.prefix(1))
    again()
    keepSettings()
    return answer
  }

  /// Writes down what the lock is being asked, and whatever else the same tap is about to ask of it.
  private func note(_ command: LockCommand, at now: Date) -> [Int] {
    let tap = Tap.current
    let all = ([command] + (tap?.rest ?? [])).filter(\.canFollow)
    guard command.canFollow, !door.isShut else { return [] }
    let status = status(at: now)
    let ids = state.withLock { state in
      let new = all.map { state.wait(for: $0, at: now, night: $0.night(status)) }
      state.noted += new
      state.asked += 1
      return new.map(\.id)
    }
    startWriting()
    // The others ask for themselves in a moment. Until they have, this is all there is of them.
    if let tap, ids.count > 1 { tap.whenOver { [self] in forget(ids.dropFirst()) } }
    return ids
  }
  private func forget(_ ids: ArraySlice<Int>) {
    guard !ids.isEmpty else { return }
    state.withLock { state in
      state.noted.removeAll { ids.contains($0.id) }
      state.asked += 1
    }
    startWriting()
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
      if let same = before.looked(at: now), asked.lock.isSame(as: same) {
        return (asked.answer, false)
      }
      let night = command.night(before.status(at: now))
      state.waiting.append(state.wait(for: command, at: now, night: night))
      state.ahead = asked.lock
      state.asked += 1
      defer { state.isAtWork = true }
      return (asked.answer, !state.isAtWork)
    }
    // Now, and not when the lock has done what it's at: that may be never.
    if answer != nil { startWriting() }
    if begins { Task.detached(priority: .userInitiated) { [self] in await work() } }
    return answer
  }

  /// Nil when the lock says something its book alone doesn't, such as that its files are gone.
  private func inMind(at now: Date) -> (any LockInMind)? {
    lock.inMind().flatMap { $0.status(at: now) == lock.status(at: now) ? $0 : nil }
  }

  // MARK: Doing

  private func work() async {
    while next() != nil {
      // Written down first. If it can't be, it's done all the same.
      await written()
      guard let (all, goal) = next(), let last = all.last else { return }
      // One tap asks for several things, and all of them are one change to the lock.
      let some = fewer(all)
      guard let refused = await send(some) else { return drop() }
      // What a refused one would have replaced is asked for after all.
      if let end = refused.max(), some.count < all.count {
        let ids = Set(some.map(\.id))
        let left = all.filter { $0.id < end && !ids.contains($0.id) }
        guard await send(left) != nil else { return drop() }
      }
      let isOver = again(without: Set(all.map(\.id)))
      // Its timers may be refused without the lock saying no.
      if let goal, !lock.status(at: last.at).says(theSameAs: goal.status(at: last.at)) {
        hears.changed()
      }
      if isOver { hears.caughtUp() }
      keepSettings()
    }
  }

  /// Which of them the lock wouldn't do. Nil when everything is being deleted.
  private func send(_ some: [Waiting]) async -> [Int]? {
    var refused: [Int] = []
    for one in some {
      guard door.enter() else { return nil }
      let answer = await lock.send(one.command, at: one.at)
      door.leave()
      guard case .refused(let why, _) = answer else { continue }
      refused.append(one.id)
      hears.refused(one.command, sent: one.at, why)
    }
    return refused
  }

  /// Comes back once all that was asked by now is written down, or is known not to be.
  func written() async {
    await withCheckedContinuation { waiting in
      let isWritten = state.withLock { state in
        if state.written >= state.asked { return true }
        state.unwritten.append((state.asked, waiting))
        return false
      }
      if isWritten { waiting.resume() }
    }
  }

  private func startWriting() {
    let begins = state.withLock { state in
      guard !state.isWriting else { return false }
      state.isWriting = true
      return true
    }
    if begins { pen.async { [self] in writeAll() } }
  }

  private func writeAll() {
    while let (all, count) = state.withLock({ state -> ([Waiting], Int)? in
      guard state.written < state.asked else {
        state.isWriting = false
        return nil
      }
      return ((state.waiting + state.noted).sorted { $0.id < $1.id }, state.asked)
    }) {
      write(all)
      let done = state.withLock { state in
        state.written = count
        defer { state.unwritten.removeAll { $0.count <= count } }
        return state.unwritten.filter { $0.count <= count }
      }
      for one in done { one.waiting.resume() }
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

  private func write(_ all: [Waiting]) {
    guard !door.isShut, let file = phone.asked else { return }
    if all.isEmpty {
      file.delete()
    } else {
      file.write(LockAsked(all.map { .init($0.command, at: $0.at, night: $0.night) }))
    }
  }

  /// Everything is being deleted, and so is what was asked.
  private func drop() {
    state.withLock { state in
      (state.waiting, state.noted) = ([], [])
      state.ahead = nil
    }
    _ = next()
  }

  /// The lock has moved on, so what waits is put on top of how it is now. That's worked out before it's
  /// this one's turn, since a page may be asking. True when nothing waits.
  @discardableResult
  private func again(without done: Set<Int> = []) -> Bool {
    while true {
      let left = state.withLock { $0.waiting.filter { !done.contains($0.id) } }
      let new = left.first.map { first in
        left.reduce(inMind(at: first.at)) { mind, one in
          mind?.after(one.command, at: one.at)?.lock ?? mind
        }
      }
      let isSo = state.withLock { state in
        guard state.waiting.filter({ !done.contains($0.id) }).map(\.id) == left.map(\.id) else {
          return false
        }
        (state.waiting, state.ahead) = (left, new ?? nil)
        if !done.isEmpty { state.asked += 1 }
        return true
      }
      if isSo {
        if !done.isEmpty { startWriting() }
        return left.isEmpty
      }
    }
  }

  /// Several changes to one thing are one: any that make no difference to how it ends are left out.
  private func fewer(_ all: [Waiting]) -> [Waiting] {
    guard all.count > 1, let last = all.last, let mind = lock.inMind() else { return all }
    func end(_ some: [Waiting]) -> (any LockInMind)? {
      some.reduce(Optional(mind)) { $0?.after($1.command, at: last.at)?.lock }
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
      state.settings = Task.detached { [self] in
        await before?.value
        // Let go meanwhile, so what would be kept is about to be deleted.
        guard !Task.isCancelled, door.enter() else { return }
        await phone.keepSettings(of: self)
        door.leave()
      }
    }
  }

  // MARK: The app closed in between

  /// What the last opening answered and didn't get to do. Each says how something is to be and not what
  /// to add, so one that was done after all changes nothing. Gives why the lock wouldn't do one of them.
  static func finish(
    _ file: (any Storing<LockAsked>)?, with lock: any StartingLock, at now: Date,
    in calendar: Calendar
  ) async -> LockAnswer.Refusal? {
    guard let file, let asked = file.read().value else { return nil }
    let due = asked.due(at: now, lock, in: calendar)
    var no: LockAnswer.Refusal?
    if !due.isEmpty {
      // Before it's begun on: if it ends the app, it isn't tried for ever.
      file.write(
        LockAsked(
          due.map { .init($0.command, at: $0.at, night: $0.night, tries: ($0.tries ?? 0) + 1) }))
      for one in due {
        if case .refused(let why, _) = await lock.send(one.command, at: now) { no = why }
      }
    }
    file.delete()
    return no
  }

  // MARK: Reading

  private var ahead: (any LockInMind)? { state.withLock { $0.ahead } }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    let mind = ahead ?? inMind(at: now)
    return mind?.after(command, at: now)?.answer ?? lock.would(command, at: now)
  }
  func status(at now: Date) -> LockStatus { ahead?.status(at: now) ?? lock.status(at: now) }
  func look(at now: Date) async {
    await lock.look(at: now)
    again()
  }
  func seen(_ places: [UUID: Bool], at now: Date) async {
    await lock.seen(places, at: now)
    again()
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

extension LockStatus {
  /// Whether the same apps are shut, or open for a while, as in the other.
  fileprivate func holds(asSameAs other: LockStatus) -> Bool {
    func holding(_ status: LockStatus) -> LockState? {
      switch status.state {
      case .locked, .waiting, .unlocked, .overdue: status.state
      default: nil
      }
    }
    return holding(self) == holding(other) && daytime == other.daytime
  }

  /// Its version counts looks, and nobody is shown it.
  fileprivate func says(theSameAs other: LockStatus) -> Bool {
    state == other.state && span == other.span && tonight == other.tonight
      && waiting == other.waiting && daytime == other.daytime && next == other.next
      && hasNoTimerToLock == other.hasNoTimerToLock && skippedToday == other.skippedToday
      && daytimeWaiting == other.daytimeWaiting && unlocksLeft == other.unlocksLeft
  }
}
