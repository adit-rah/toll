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
