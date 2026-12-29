import Foundation
import SavedFiles
import Synchronization

/// Where files are written while nobody waits. What's asked in one lane is done in the order it was asked,
/// and a newer change to a file takes the place of an older one. Lanes don't wait for each other.
public final class Behind: Sendable {
  private struct Job: Sendable {
    let id: String
    let work: @Sendable () -> Void
  }
  private struct Lane {
    var jobs: [Job] = []
    var isAtWork = false
  }
  private struct State {
    var lanes: [String: Lane] = [:]
    var waiting: [CheckedContinuation<Void, Never>] = []
    var hear: (@Sendable () -> Void)?
    var held: [String: Int] = [:]
    var isSettled: Bool { lanes.isEmpty }
  }
  private let state = Mutex(State())

  public init() {}

  /// Told each time a file couldn't be saved. What it was to hold is kept, and tried again.
  public func whenUnsaved(_ hear: @escaping @Sendable () -> Void) {
    state.withLock { $0.hear = hear }
  }
  func couldNotSave() { state.withLock { $0.hear }?() }

  /// `work` is done once whatever else is in the lane is. One with the same `id` that hasn't begun is
  /// dropped: this one says it all.
  func ask(_ id: String, in lane: String, _ work: @escaping @Sendable () -> Void) {
    let begins = state.withLock { state in
      var now = state.lanes[lane] ?? Lane()
      now.jobs.removeAll { $0.id == id }
      now.jobs.append(Job(id: id, work: work))
      defer { state.lanes[lane] = now }
      if now.isAtWork || state.held[lane] != nil { return false }
      now.isAtWork = true
      return true
    }
    // A thread of its own while there's work. A disk that hangs mustn't take one that everything runs on.
    if begins { begin(lane) }
  }

  private func begin(_ lane: String) {
    DispatchQueue(label: "saving", qos: .userInitiated).async { [self] in run(lane) }
  }

  /// Nothing more is begun in this lane until as many have let go of it. What was asked is kept in mind.
  public func hold(_ lane: String) { state.withLock { $0.held[lane, default: 0] += 1 } }
  public func letGo(_ lane: String) {
    let begins = state.withLock { state in
      let left = (state.held[lane] ?? 1) - 1
      state.held[lane] = left > 0 ? left : nil
      guard left <= 0, let now = state.lanes[lane], !now.isAtWork else { return false }
      state.lanes[lane]?.isAtWork = true
      return true
    }
    if begins { begin(lane) }
  }

  private func run(_ lane: String) {
    while let job = next(in: lane) { job.work() }
  }

  private func next(in lane: String) -> Job? {
    let (job, freed) = state.withLock { state -> (Job?, [CheckedContinuation<Void, Never>]) in
      if state.lanes[lane]?.jobs.isEmpty == false {
        // Held since: the rest waits, and begins again when it's let go.
        guard state.held[lane] == nil else {
          state.lanes[lane]?.isAtWork = false
          return (nil, [])
        }
        return (state.lanes[lane]?.jobs.removeFirst(), [])
      }
      state.lanes[lane] = nil
      guard state.isSettled else { return (nil, []) }
      defer { state.waiting = [] }
      return (nil, state.waiting)
    }
    for one in freed { one.resume() }
    return job
  }

  /// Comes back once everything asked so far is on the disk, or couldn't be put there.
  public func settled() async {
    await withCheckedContinuation { waiting in
      let isSettled = state.withLock { state in
        if state.isSettled { return true }
        state.waiting.append(waiting)
        return false
      }
      if isSettled { waiting.resume() }
    }
  }
}
