import Foundation
import Promises
import SavedFiles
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
    /// This run's.
    var names = Names()
  }
  let state = Mutex(State())
  private let file = DiaryFile()
  let clock: @Sendable () -> Date

  public init(clock: @escaping @Sendable () -> Date) { self.clock = clock }

  public func note(_ step: Step) {
    if case .started = step { state.withLock { $0.names = Names() } }
    add { step.words(&$0) }
  }

  /// The number to finish the line with, once there's an answer. `isOpen` is a line that waits for one.
  /// `words` has nothing in it that `Names` hasn't seen, or gives nil for no line.
  @discardableResult
  func add(isOpen: Bool = false, _ words: (inout Names) -> String?) -> Int? {
    let now = clock()
    return state.withLock { state in
      guard let words = words(&state.names) else { return nil }
      let line = Line(at: now, words: words, isOpen: isOpen)
      state.last += 1
      state.lines.append((state.last, line))
      state.trim()
      // In here, so that the file has them in the same order.
      file.add(line, state.last)
      return state.last
    }
  }

  /// For a test: what the last line would be if this were noted now.
  public func wouldSay(_ step: Step) -> String? {
    let lines = state.withLock { state -> [Line]? in
      var names = state.names
      guard let words = step.words(&names) else { return nil }
      return state.lines.map(\.line) + [Line(at: .distantPast, words: words)]
    }
    return lines.flatMap { Run.counted($0).last?.said }
  }

  func finish(_ token: Int, _ answer: String) {
    state.withLock { state in
      guard let index = state.lines.lastIndex(where: { $0.token == token }) else { return }
      state.lines[index].line.words += ": \(answer)"
      state.lines[index].line.isOpen = false
      file.add(state.lines[index].line, token)
    }
  }

  /// From now on each step goes into the file in `folder` too, off this thread. Those of earlier runs are
  /// read from it first. Nobody waits for any of it, and what fails is let go.
  public func begin(in folder: URL, _ disk: any Disk) {
    file.begin(in: folder, disk) { [weak self] in self?.addEarlier($0) }
  }

  private func addEarlier(_ earlier: [Line]) {
    state.withLock { state in
      // Deleted meanwhile.
      guard !state.hasEarlier else { return }
      state.hasEarlier = true
      state.lines = earlier.map { (0, $0) } + state.lines
      state.trim()
    }
  }

  /// For a test: once everything so far is in the file, or was let go.
  public func waitForFile() { file.wait() }

  /// Everything goes, in memory. The file goes with the rest of the app's.
  func forget() {
    state.withLock { state in
      state.lines = []
      state.dropped = 0
      state.hasEarlier = true
      file.forget()
    }
  }

  /// Each step in its own words, with no times.
  public var said: [String] { Run.counted(lines().kept).map(\.said) }

  func lines() -> (kept: [Line], dropped: Int) {
    state.withLock { ($0.lines.map(\.line), $0.dropped) }
  }

  /// Around the one place where the app carries out what a page asks for. The line is there before the
  /// step is, so one that never comes back shows as not finished.
  @MainActor public func around(
    _ step: PageStep, _ snapshot: @MainActor () -> Snapshot,
    carry: @MainActor () async -> PageInput?
  ) async -> PageInput? {
    if case .send(.lock(.deleteEverything)) = step { forget() }
    guard let token = add(isOpen: true, { Step.words(step, &$0) }) else { return await carry() }
    let began = clock()
    let before = seen.withLock { $0 }
    let answer = await carry()
    finish(token, Self.said(step, answer, since: began, before, snapshot()))
    return answer
  }

  /// The commands of one tap, which go out together and are told from one look at how things stand.
  @MainActor public func around(
    together steps: [PageStep], _ snapshot: @MainActor () -> Snapshot,
    carry: @MainActor () async -> [PageInput]
  ) async -> [PageInput] {
    if steps.contains(.send(.lock(.deleteEverything))) { forget() }
    let lines = steps.map { step in (step, add(isOpen: true, { Step.words(step, &$0) })) }
    let began = clock()
    let before = seen.withLock { $0 }
    let answers = await carry()
    guard lines.contains(where: { $0.1 != nil }) else { return answers }
    let now = snapshot()
    for case (let step, let token?) in lines {
      let answer = answers.first { $0 == .failed(step) }
      finish(token, Self.said(step, answer, since: began, before, now))
    }
    return answers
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
    add { "from outside: \($0.command(command)): \(said)" }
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
