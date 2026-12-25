import Foundation

/// Writes files in an older shape once in today's, so they needn't go through their steps at every
/// opening. The older one is kept aside.
public struct TodaysShape: Job {
  public let name = "todaysShape"
  private let files: [any Reshaping]

  public init(_ files: [any Reshaping]) { self.files = files }

  public func next(at time: JobTime) -> Went {
    var isStuck = false
    for file in files {
      switch file.reshape() {
      case .more: return .more
      case .notNow: isStuck = true
      case .done: continue
      }
    }
    return isStuck ? .notNow : .done
  }
}

/// A file that can be written again in today's shape.
public protocol Reshaping: Sendable {
  /// `more` when it was written now.
  func reshape() -> Went
}

extension NightsFile: Reshaping { public func reshape() -> Went { store.reshape() } }
extension SettingsFile: Reshaping { public func reshape() -> Went { store.reshape() } }
extension AnswersFile: Reshaping { public func reshape() -> Went { store.reshape() } }

extension SavedStore: Reshaping {
  /// Only a whole one. With something broken in it, writing it would make a lost answer look like one
  /// that was never given, and that's for the part it belongs to.
  public func reshape() -> Went {
    guard isOnlyOlder else { return .done }
    return change { _ in } == .saved ? .more : .notNow
  }
}
