import Foundation
import PlanEngine
import Promises

/// plan.json in a folder it's given.
public struct PlanFile: PlanStore {
  let url: URL

  public init(folder: URL) { url = folder.appendingPathComponent(Planner.fileName) }

  public func read() -> PlanStored {
    guard FileManager.default.fileExists(atPath: url.path) else { return .nothing }
    return (try? Data(contentsOf: url)).map { .data($0) } ?? .unreadable
  }

  public func write(_ data: Data) {
    try? FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    #if os(iOS)
      try? data.write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
    #else
      try? data.write(to: url, options: .atomic)
    #endif
  }

  public func delete() { try? FileManager.default.removeItem(at: url) }
}

extension Planner {
  /// `folder` holds plan.json, which only the plan writes.
  public convenience init(
    folder: URL, lock: any LockPart, calendar: @escaping @Sendable () -> Calendar
  ) {
    self.init(store: PlanFile(folder: folder), lock: lock, calendar: calendar)
  }
}
