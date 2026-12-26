import Foundation
import Promises

/// What a page asks of iPhone itself.
public protocol AskingPhone: Sendable {
  /// Nil when this version can't ask it yet, or it isn't a yes or no.
  func ask(_ question: SystemQuestion) async -> Bool?
  /// These three give false when nothing was opened, so that a page never leaves a tap unanswered.
  func call(_ number: String) async -> Bool
  func text(_ number: String) async -> Bool
  func open(_ link: URL) async -> Bool
  func share(_ shared: Shared) async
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
