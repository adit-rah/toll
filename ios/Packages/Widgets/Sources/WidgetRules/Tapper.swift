import Foundation
import Promises

/// One tap on one button: it's sent once, however often it's pressed, and what was asked and what
/// came of it can be counted.
public actor Tapper {
  /// Sends a command and says what the lock answered, when it was the lock that was asked.
  public typealias Send = @Sendable (AppCommand) async -> Done

  public struct Done: Sendable {
    public var answer: LockAnswer?
    /// The lock afterwards, when it can be asked.
    public var status: LockStatus?

    public init(answer: LockAnswer? = nil, status: LockStatus? = nil) {
      self.answer = answer
      self.status = status
    }
  }

  private var running: [String: Task<[String: String], Never>] = [:]
  private var ended: [String: Date] = [:]
  private var tapsSinceStart = 0

  public init() {}

  /// What to count, or nil when this was the same tap again. `clock` says when it is now.
  /// `closed`: the app wasn't running. `restarted`: the first tap since the iPhone restarted.
  @discardableResult
  public func tap(
    _ tap: WidgetTap, closed: Bool, restarted: Bool, clock: @Sendable () -> Date,
    send: @escaping Send
  ) async -> [String: String]? {
    let key = tap.text
    let start = clock()
    if let task = running[key] {
      _ = await task.value
      return nil
    }
    if let last = ended[key], start.timeIntervalSince(last) < Numbers.sameTap { return nil }
    let task = Task { () -> [String: String] in
      let done = await send(tap.command)
      return [
        "asked": key.split(separator: ":").first.map(String.init) ?? key,
        "answer": Self.said(done.answer),
        "locked": done.status?.isLocked == true ? "1" : "0",
      ]
    }
    running[key] = task
    var counted = await task.value
    let end = clock()
    running[key] = nil
    ended[key] = end
    counted["closed"] = closed ? "1" : "0"
    counted["restarted"] = restarted ? "1" : "0"
    counted["ms"] = String(Int((end.timeIntervalSince(start) * 1000).rounded()))
    return counted
  }

  private static func said(_ answer: LockAnswer?) -> String {
    switch answer {
    case nil: "none"
    case .done: "done"
    case .fromMorning: "fromMorning"
    case .refused(let why, _): "refused.\(why.rawValue)"
    }
  }
}
