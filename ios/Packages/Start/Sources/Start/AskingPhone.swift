import Foundation
import Promises

/// What a page asks of iPhone itself.
public protocol AskingPhone: Sendable {
  /// Nil when this version can't ask it yet, or it isn't a yes or no.
  func ask(_ question: SystemQuestion) async -> Bool?
  func call(_ number: String) async
  func text(_ number: String) async
  func open(_ link: URL) async
  func share(_ shared: Shared) async
}
