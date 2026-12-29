import Foundation
import Promises
import Synchronization

/// One command of the plan's that asked something of the lock, kept a while: the lock answers from memory,
/// and can still find that it can't.
struct Asked {
  var sent: [Sent]
  /// The plan, and the lock's usual hours, on either side of it.
  var before: State
  var after: State
  var hours: (before: UsualHours?, after: UsualHours?)

  struct Sent: Equatable {
    let command: LockCommand
    let at: Date
  }
  /// More than anyone taps before the lock has said how it went.
  static let kept = 16
}

/// The lock as the plan has it: it notes what each of the plan's commands sends.
final class NotedLock: LockPart {
  final class Notes: Sendable {
    let sent = Mutex<[Asked.Sent]>([])
  }
  @TaskLocal static var notes: Notes?

  private let lock: any LockPart
  init(_ lock: any LockPart) { self.lock = lock }

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    Self.notes?.sent.withLock { $0.append(.init(command: command, at: now)) }
    return await lock.send(command, at: now)
  }
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
  func notes() -> LockNotes { lock.notes() }
  func look(at now: Date) async { await lock.look(at: now) }
  func seen(_ places: [UUID: Bool], at now: Date) async { await lock.seen(places, at: now) }
}

extension Planner {
  /// Runs one command, and remembers it if the lock was asked for anything on the way.
  func noting<T: Sendable>(_ run: () async -> T) async -> T {
    let notes = NotedLock.Notes()
    let (before, hours) = (kept.withLock { $0.state }, lock.usual())
    let answer = await NotedLock.$notes.withValue(notes) { await run() }
    let sent = notes.sent.withLock { $0 }
    if !sent.isEmpty {
      let after = lock.usual()
      kept.withLock {
        $0.asked.append(
          Asked(sent: sent, before: before, after: $0.state, hours: (hours, after)))
        $0.asked = $0.asked.suffix(Asked.kept)
      }
    }
    return answer
  }

  /// Takes back what the plan made of that very command, and leaves what was tapped after it. Nothing
  /// changes for one that the plan didn't send.
  public func lockRefused(_ command: LockCommand, asked at: Date, at now: Date) {
    let sent = Asked.Sent(command: command, at: at)
    let found = kept.withLock { kept -> Asked? in
      guard let index = kept.asked.lastIndex(where: { $0.sent.contains(sent) }) else {
        return nil
      }
      let one = kept.asked.remove(at: index)
      for later in kept.asked.indices.dropFirst(index) {
        kept.asked[later].before.takeBack(from: one.after, to: one.before)
        kept.asked[later].after.takeBack(from: one.after, to: one.before)
        if kept.asked[later].hours.before == one.hours.after {
          kept.asked[later].hours.before = one.hours.before
        }
      }
      return one
    }
    guard let found else { return }
    let entries: (Int, Int) = read(at: now) {
      let before = $0.state.history.count
      $0.state.takeBack(from: found.after, to: found.before)
      return (before, $0.state.history.count)
    }
    kept.withLock { kept in
      guard let undo = kept.undo else { return }
      // The change that was refused is gone already. One made after it can still be taken back.
      guard undo.before != found.before else {
        kept.undo = nil
        return
      }
      var was = undo.before
      was.takeBack(from: found.after, to: found.before)
      kept.undo = Undo(
        kind: undo.kind, before: was,
        hours: undo.hours == found.hours.after ? found.hours.before : undo.hours,
        entries: undo.entries - (entries.0 - entries.1))
    }
    // It asked for several things together, and the hours were taken before one of the others wasn't.
    let isHours = if case .setUsual = command { true } else { false }
    if !isHours, let hours = found.hours.before, hours != found.hours.after,
      lock.usual() == found.hours.after
    {
      Task { [lock] in _ = await lock.send(.setUsual(hours), at: now) }
    }
  }
}

extension State {
  /// Undoes one change and keeps whatever else has changed since. It goes by the saved form, where every
  /// answer, line and entry has its own place.
  mutating func takeBack(from after: State, to before: State) {
    if self == after {
      self = before
      return
    }
    guard let now = tree, let after = after.tree, let before = before.tree else { return }
    let new = Self.merged(now, from: after, to: before)
    guard let new, let data = try? JSONSerialization.data(withJSONObject: new),
      let state = try? JSONDecoder().decode(State.self, from: data)
    else { return }
    self = state
  }

  private var tree: NSDictionary? {
    encoded.flatMap { try? JSONSerialization.jsonObject(with: $0) as? NSDictionary }
  }

  private static func merged(_ now: Any?, from after: Any?, to before: Any?) -> Any? {
    if isSame(after, before) { return now }
    if isSame(now, after) { return before }
    if let now = now as? NSDictionary, let after = (after ?? NSDictionary()) as? NSDictionary,
      let before = (before ?? NSDictionary()) as? NSDictionary
    {
      let all = NSMutableDictionary()
      for key in Set((now.allKeys + before.allKeys).compactMap { $0 as? String }) {
        if let value = merged(now[key], from: after[key], to: before[key]) {
          all[key] = value
        }
      }
      return all
    }
    if let now = now as? [Any], let after = (after ?? [Any]()) as? [Any],
      let before = (before ?? [Any]()) as? [Any]
    {
      var all = now
      for one in without(after, before) {
        if let index = all.lastIndex(where: { isSame($0, one) }) { all.remove(at: index) }
      }
      return all + without(before, after).filter { one in !all.contains { isSame($0, one) } }
    }
    // Changed again since: the newer one stands.
    return now
  }

  /// What's in the first and not in the second.
  private static func without(_ some: [Any], _ others: [Any]) -> [Any] {
    var left = others
    return some.filter { one in
      guard let index = left.firstIndex(where: { isSame($0, one) }) else { return true }
      left.remove(at: index)
      return false
    }
  }

  private static func isSame(_ one: Any?, _ other: Any?) -> Bool {
    switch (one, other) {
    case (nil, nil): return true
    case (let one as [Any], let other as [Any]):
      // Sets are saved in any order.
      return one.count == other.count && without(one, other).isEmpty
    case (let one as NSDictionary, let other as NSDictionary):
      return one.count == other.count
        && one.allKeys.allSatisfy { isSame(one[$0], other[$0]) }
    case (let one as NSObject, let other as NSObject): return one.isEqual(other)
    default: return false
    }
  }
}
