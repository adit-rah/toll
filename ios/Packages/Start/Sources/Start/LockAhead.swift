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
  }
  private struct State {
    /// Asked, answered, and not done yet.
    var waiting: [Waiting] = []
    var last = 0
    /// The lock once all of `waiting` is done. Nil when nothing waits: then it's asked itself.
    var ahead: (any LockInMind)?
    /// The lock and its book said the same at this moment.
    var agreed: (at: Date, mind: any LockInMind)?
    var isAtWork = false
    var idle: [CheckedContinuation<Void, Never>] = []
    /// Asked, and not in the file yet.
    var isUnwritten = false
    var unwritten: [CheckedContinuation<Void, Never>] = []
    var settings: Task<Void, Never>?
    var refused: (@Sendable (LockCommand, LockAnswer.Refusal, LockStatus) -> Void)?
  }

  let lock: any StartingLock
  let phone: any StartingPhone
  let door: Door
  private let state = Mutex(State())

  init(lock: any StartingLock, phone: any StartingPhone, door: Door) {
    (self.lock, self.phone, self.door) = (lock, phone, door)
  }

  /// Told of a command that was answered and that the lock then wouldn't do.
  func whenRefused(
    _ hear: @escaping @Sendable (LockCommand, LockAnswer.Refusal, LockStatus) -> Void
  ) {
    state.withLock { $0.refused = hear }
  }

  // MARK: Asking

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if let answer = take(command, at: now) { return answer }
    // A way out waits for nothing that was asked before it.
    if !command.isWayOut, command != .imUp { await idle() }
    let answer = await lock.send(command, at: now)
    askAgain()
    again()
    keepSettings()
    return answer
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
      state.last += 1
      state.waiting.append(Waiting(id: state.last, command: command, at: now))
      state.ahead = asked.lock
      state.isUnwritten = true
      defer { state.isAtWork = true }
      return (asked.answer, !state.isAtWork)
    }
    if begins { Task.detached(priority: .userInitiated) { [self] in await work() } }
    return answer
  }

  /// Nil when the lock says something its book alone doesn't, such as that its files are gone.
  private func inMind(at now: Date) -> (any LockInMind)? {
    agreed(at: now) ?? agrees(at: now, with: lock.status(at: now))
  }
  private func agrees(at now: Date, with status: LockStatus) -> (any LockInMind)? {
    guard let mind = lock.inMind(), mind.status(at: now) == status else { return nil }
    state.withLock { $0.agreed = (now, mind) }
    return mind
  }
  /// The same for whoever has just asked the lock.
  func inMind(at now: Date, is status: LockStatus) -> (any LockInMind)? {
    guard let ahead else { return agreed(at: now) ?? agrees(at: now, with: status) }
    return ahead.status(at: now) == status ? ahead : nil
  }

  /// How long iPhone isn't asked again whether apps are shut, while the lock's own book stays the same. A
  /// tap reads the lock several times over, and each asks about twenty shields.
  private static let agreesFor: TimeInterval = 10

  private func agreed(at now: Date) -> (any LockInMind)? {
    guard let agreed = state.withLock({ $0.agreed }),
      (0..<Self.agreesFor).contains(now.timeIntervalSince(agreed.at)),
      lock.inMind()?.isSame(as: agreed.mind) == true
    else { return nil }
    return agreed.mind
  }
  private func askAgain() { state.withLock { $0.agreed = nil } }

  // MARK: Doing

  private func work() async {
    while let all = next() {
      // Written down first. If it can't be, it's done all the same.
      write(all)
      // One tap asks for several things, and all of them are one change to the lock.
      guard isWritten(all.count) else { continue }
      for one in fewer(all) {
        guard door.enter() else { return drop() }
        let answer = await lock.send(one.command, at: one.at)
        askAgain()
        door.leave()
        guard case .refused(let why, let status) = answer else { continue }
        state.withLock { $0.refused }?(one.command, why, status)
      }
      if again(without: Set(all.map(\.id))) { write([]) }
      keepSettings()
    }
  }

  /// False when more was asked meanwhile.
  private func isWritten(_ count: Int) -> Bool {
    let (isAll, waiting) = state.withLock {
      state -> (Bool, [CheckedContinuation<Void, Never>]) in
      guard state.waiting.count == count else { return (false, []) }
      defer { state.unwritten = [] }
      state.isUnwritten = false
      return (true, state.unwritten)
    }
    for one in waiting { one.resume() }
    return isAll
  }

  /// Comes back once all that was asked by now is written down, or is known not to be.
  func written() async {
    await withCheckedContinuation { waiting in
      let isWritten = state.withLock { state in
        if state.isUnwritten { state.unwritten.append(waiting) }
        return !state.isUnwritten
      }
      if isWritten { waiting.resume() }
    }
  }

  /// Nil once there's nothing more to do, and then whoever waits for that is let go.
  private func next() -> [Waiting]? {
    let (all, idle) = state.withLock { state -> ([Waiting], [CheckedContinuation<Void, Never>]) in
      guard state.waiting.isEmpty else { return (state.waiting, []) }
      state.isAtWork = false
      defer { state.idle = [] }
      return ([], state.idle)
    }
    for one in idle { one.resume() }
    return all.isEmpty ? nil : all
  }

  private func write(_ all: [Waiting]) {
    guard !door.isShut, let file = phone.asked else { return }
    if all.isEmpty {
      file.delete()
    } else {
      file.write(LockAsked(all.map { .init($0.command, at: $0.at) }))
    }
  }

  /// Everything is being deleted, and so is what was asked.
  private func drop() {
    state.withLock { state in
      state.waiting = []
      state.ahead = nil
    }
    _ = isWritten(0)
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
        return true
      }
      if isSo { return left.isEmpty }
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
  /// to add, so one that was done after all changes nothing.
  static func finish(
    _ file: (any Storing<LockAsked>)?, with lock: any LockPart, at now: Date, in calendar: Calendar
  ) async {
    guard let file, let asked = file.read().value else { return }
    for command in asked.due(at: now, in: calendar) { _ = await lock.send(command, at: now) }
    file.delete()
  }

  // MARK: Reading

  private var ahead: (any LockInMind)? { state.withLock { $0.ahead } }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    let mind = ahead ?? inMind(at: now)
    return mind?.after(command, at: now)?.answer ?? lock.would(command, at: now)
  }
  func status(at now: Date) -> LockStatus {
    if let mind = ahead ?? agreed(at: now) { return mind.status(at: now) }
    let status = lock.status(at: now)
    _ = agrees(at: now, with: status)
    return status
  }
  func look(at now: Date) async {
    await lock.look(at: now)
    askAgain()
    again()
  }
  func seen(_ places: [UUID: Bool], at now: Date) async {
    await lock.seen(places, at: now)
    askAgain()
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
}
