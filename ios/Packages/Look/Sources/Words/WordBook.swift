import Foundation
import Promises

/// Where a sentence shows, which decides how long it may be and what it may say.
public enum Place: Sendable, CaseIterable {
  case headline, text, button
  /// A row's name, a section, a tab, a choice's second line.
  case label
  case widget
  case notificationTitle, notificationBody
  /// Anything about a friend or their window.
  case friend
}

/// A sentence and where it shows.
public struct Line: Sendable, Hashable {
  public let phrase: Phrase
  public let place: Place

  public init(_ phrase: Phrase, _ place: Place) {
    self.phrase = phrase
    self.place = place
  }
}

/// Every sentence one part can say, with the name given. Each screen keeps its own book beside it and
/// its test is one line: `#expect(WordCheck.findings(in: TonightWords.self).isEmpty)`.
public protocol WordBook {
  init(name: AppName)
  /// Each sentence in every form it takes: one and many, noon and midnight, the longest names.
  var lines: [Line] { get }
}
