import Foundation
import Promises

/// What a page asks of iPhone itself.
public protocol AskingPhone: Sendable {
  /// Nil when this version can't ask it yet, or it isn't a yes or no.
  func ask(_ question: SystemQuestion) async -> Bool?
  /// What they've answered before, read without asking. Nil when nobody has been asked, or iPhone
  /// won't say.
  func already(_ question: SystemQuestion) async -> Bool?
  /// iPhone's own list of apps, for the two questions about them. Nil when nothing was chosen. The
  /// choice comes back this way so that whoever asked is the one who hands it to the lock.
  func chooseApps(_ question: SystemQuestion) async -> AppChoice?
  /// The same list, for a daytime lock's own apps.
  func chooseApps(for daytime: UUID) async -> AppChoice?
  /// These three give false when nothing was opened, so that a page never leaves a tap unanswered.
  func call(_ number: String) async -> Bool
  func text(_ number: String) async -> Bool
  func open(_ link: URL) async -> Bool
  func share(_ shared: Shared) async
  /// The same, false when what was to be shared couldn't be made.
  func shareMade(_ shared: Shared) async -> Bool
}

extension AskingPhone {
  public func already(_ question: SystemQuestion) async -> Bool? { nil }

  public func chooseApps(_ question: SystemQuestion) async -> AppChoice? { nil }

  public func chooseApps(for daytime: UUID) async -> AppChoice? { nil }

  public func shareMade(_ shared: Shared) async -> Bool {
    await share(shared)
    return true
  }
}

extension Shared {
  /// What goes on the share sheet as words. Nil for what goes as something else, or has to be made
  /// into a picture or a file first.
  public var words: String? {
    switch self {
    case .report(let lines): lines.joined(separator: "\n\n")
    case .notes(let lines): lines.joined(separator: "\n")
    case .window, .invitation, .file: nil
    }
  }
}
