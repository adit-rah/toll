import Foundation
import Promises
import StageRules
import Synchronization

/// The app's last steps, in order. It stands beside the app and is only told: nothing it keeps is read
/// to decide anything, and a part never knows it's there.
public final class Diary: Sendable {
  public static let most = 300

  struct State {
    var lines: [(token: Int, line: Line)] = []
    var last = 0
    /// Lines that had to make room for newer ones.
    var dropped = 0
    /// What an earlier run left is in, or isn't wanted any more.
    var hasEarlier = false
  }
  let state = Mutex(State())
  let clock: @Sendable () -> Date

  public init(clock: @escaping @Sendable () -> Date) { self.clock = clock }

  public func note(_ step: Step) {
    if let words = step.words { add(words) }
  }

  /// The number to finish the line with, once there's an answer.
  @discardableResult
  func add(_ words: String) -> Int {
    let line = Line(at: clock(), words: words)
    return state.withLock { state in
      state.last += 1
      state.lines.append((state.last, line))
      state.trim()
      return state.last
    }
  }

  func finish(_ token: Int, _ answer: String) {
    state.withLock { state in
      guard let index = state.lines.lastIndex(where: { $0.token == token }) else { return }
      state.lines[index].line.words += ": \(answer)"
    }
  }

  /// Everything goes, in memory. The file goes with the rest of the app's.
  func forget() {
    state.withLock { state in
      state.lines = []
      state.dropped = 0
      state.hasEarlier = true
    }
  }

  /// Each step in its own words, with no times.
  public var said: [String] { lines().kept.map(\.words) }

  func lines() -> (kept: [Line], dropped: Int) {
    state.withLock { ($0.lines.map(\.line), $0.dropped) }
  }

  /// Around the one place where the app carries out what a page asks for. The line is there before the
  /// step is, so one that never comes back shows as a line with no answer.
  @MainActor public func around(
    _ step: PageStep, _ snapshot: @MainActor () -> Snapshot,
    carry: @MainActor () async -> PageInput?
  ) async -> PageInput? {
    if case .send(.lock(.deleteEverything)) = step { forget() }
    guard let words = Step.words(step) else { return await carry() }
    let token = add(words)
    let began = clock()
    let before = seen.withLock { $0 }
    let answer = await carry()
    finish(token, Self.said(step, answer, since: began, before, snapshot()))
    return answer
  }

  /// The lock as the pages last saw it. Kept so that nothing has to be read before a step goes out.
  private let seen = Mutex<LockStatus?>(nil)
  public func look(at snapshot: Snapshot) { seen.withLock { $0 = snapshot.lock } }

  private static func said(
    _ step: PageStep, _ answer: PageInput?, since began: Date, _ before: LockStatus?,
    _ now: Snapshot
  ) -> String {
    switch answer {
    case .answered(_, let yes): return yes ? "yes" : "no"
    case .heard(let words): return words.isEmpty ? "heard nothing" : "heard something"
    case .failed:
      if case .send = step { return "nobody took it" }
      return "couldn't"
    default: break
    }
    guard case .send = step else { return "done" }
    if let refused = now.facts[FactKey<LockAnswer.Refusal>("lock.refused")], refused.asOf >= began {
      return "refused, \(refused.value?.rawValue ?? "nobody knows why")"
    }
    let waitsNow = before.map {
      $0.waiting != now.lock.waiting || $0.daytimeWaiting != now.lock.daytimeWaiting
    }
    let isWaiting = now.lock.waiting != nil || !now.lock.daytimeWaiting.isEmpty
    return waitsNow == true && isWaiting ? "from the morning" : "done"
  }

  /// A command from a widget, a notification or an alarm and not from a page. There the lock's own
  /// answer comes back.
  public func outside(_ command: AppCommand, _ answer: LockAnswer?) {
    let said =
      switch answer {
      case .done?: "done"
      case .fromMorning?: "from the morning"
      case .refused(let why, _)?: "refused, \(why.rawValue)"
      case nil: "sent"
      }
    add("from outside: \(Quiet.name(command)): \(said)")
  }
}

extension Diary.State {
  mutating func trim() {
    let over = lines.count - Diary.most
    guard over > 0 else { return }
    lines.removeFirst(over)
    dropped += over
  }
}
