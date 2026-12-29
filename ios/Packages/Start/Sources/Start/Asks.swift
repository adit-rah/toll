import Foundation
import Promises
import SavedFiles

/// All that was asked of the lock and isn't settled yet, in the order it was tapped. The same list is on
/// the disk. Each is done in its turn, the oldest first.
struct Asks {
  struct Ask {
    enum Stage {
      /// The tap that brought it asks for it in a moment.
      case noted
      case waiting
      /// Kept only until it's known what the last opening left: nothing older goes over it.
      case done
      /// Why is in `one`. It stays until a page has said it.
      case refused
    }
    let id: Int
    var one: LockAsked.One
    var stage = Stage.waiting
    /// Someone waits for the lock's own answer. Nobody was told yet that it's done.
    var waits: CheckedContinuation<LockAnswer, Never>?
    /// From the opening before. If the app ends while the lock is at it, it may be what ended it.
    var isLeft = false
    var isBegun = false
    /// When a page first said that it wasn't done.
    var seen: Date?

    var command: LockCommand { one.command }
    /// It was answered at once, and pages go by that.
    var isAnswered: Bool { stage == .waiting && waits == nil }
  }

  private(set) var all: [Ask] = [] { didSet { version += 1 } }
  private(set) var version = 0
  private var last = 0
  /// What the last opening left is in the list.
  private(set) var hasLeft = false

  var waiting: [Ask] { all.filter { $0.stage == .waiting } }
  /// Without those that a newer one takes the place of.
  var due: [Ask] {
    let waiting = waiting
    return waiting.filter { ask in
      !waiting.contains { $0.id > ask.id && $0.command.replaces(ask.command) }
    }
  }
  var answered: [Ask] { due.filter(\.isAnswered) }
  var refused: [Ask] { all.filter { $0.stage == .refused } }

  /// As it's written down.
  var kept: [LockAsked.One] {
    all.filter { $0.command.canFollow && $0.seen == nil }.map { ask in
      var one = ask.one
      if ask.isBegun { one.tries = (one.tries ?? 0) + 1 }
      return one
    }
  }

  // MARK: Asking

  mutating func add(
    _ command: LockCommand, at: Date, waits: CheckedContinuation<LockAnswer, Never>? = nil
  ) {
    wantsAnother(command)
    let noted = all.firstIndex { $0.stage == .noted && $0.command == command }
    let place = noted ?? all.count
    if noted == nil { append(LockAsked.One(command, at: at)) }
    (all[place].stage, all[place].one.at, all[place].waits) = (.waiting, at, waits)
  }
  /// What the same tap is about to ask for, in case the app is closed first.
  mutating func note(_ commands: [LockCommand], at: Date) {
    for command in commands
    where !all.contains(where: { $0.stage == .noted && $0.command == command }) {
      append(LockAsked.One(command, at: at))
      all[all.count - 1].stage = .noted
    }
  }
  mutating func forgetNoted() { all.removeAll { $0.stage == .noted } }
  private mutating func append(_ one: LockAsked.One) {
    last += 1
    all.append(Ask(id: last, one: one))
  }

  /// Whatever comes of the new one, an older "no" about the same has nothing more to say.
  mutating func wantsAnother(_ command: LockCommand) {
    all.removeAll { $0.stage == .refused && $0.command.isAboutTheSame(as: command) }
  }

  /// What the last opening didn't get to do comes before all that's new. One that something new takes the
  /// place of is only over once that's done, as in `ends`: until then the lock may still refuse the new
  /// one. An older "no" has nothing more to say as soon as they've asked again.
  mutating func putFirst(_ left: [LockAsked.One]) {
    let older = left.filter { one in
      let isRefused = one.no != nil || one.isGivenUp
      return !all.contains {
        ($0.stage == .done || isRefused && $0.stage != .refused) && $0.command.replaces(one.command)
      }
    }
    let new = older.map { one in
      last += 1
      var ask = Ask(id: last, one: one, isLeft: true)
      // It ended the app before, or iPhone did while the lock was at it.
      if one.isGivenUp, one.no == nil { ask.one.no = .notDone }
      if ask.one.no != nil { ask.stage = .refused }
      return ask
    }
    all = new + all.filter { $0.stage != .done }
    hasLeft = true
  }

  // MARK: Doing

  /// Whether an older one about the same is still to be done, that the page can't go by: someone waits for
  /// the lock's answer to it, or it's in a file that couldn't be read yet.
  func mayComeBefore(_ command: LockCommand) -> Bool {
    !hasLeft || waiting.contains { $0.waits != nil && $0.command.isAboutTheSame(as: command) }
  }

  mutating func begins(_ id: Int?) {
    for place in all.indices { all[place].isBegun = all[place].id == id }
  }

  /// The lock has answered. Whatever a newer one takes the place of is over once that's done. If it's
  /// refused, the older one has its turn after all.
  mutating func ends(_ ask: Ask, _ no: LockAnswer.Refusal?) {
    guard let place = all.firstIndex(where: { $0.id == ask.id }) else { return }
    (all[place].isBegun, all[place].waits) = (false, nil)
    if let no, ask.isAnswered {
      (all[place].stage, all[place].one.no) = (.refused, no)
    } else if no != nil || (hasLeft || !ask.command.canFollow) {
      all.remove(at: place)
    } else {
      all[place].stage = .done
    }
    guard no == nil else { return }
    let older = all[..<place].filter { ask.command.replaces($0.command) }.map(\.id)
    all.removeAll { older.contains($0.id) }
  }

  // MARK: Saying

  mutating func said(_ ids: [Int], at now: Date) {
    for place in all.indices where ids.contains(all[place].id) && all[place].seen == nil {
      all[place].seen = now
    }
  }
  mutating func forget(_ ids: [Int]) { all.removeAll { ids.contains($0.id) } }
  mutating func forgetAll() { all = [] }
}
