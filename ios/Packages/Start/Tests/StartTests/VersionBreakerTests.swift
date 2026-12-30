import Foundation
import Testing

@testable import Start

/// Which of two versions was there first. When that can't be told, nothing is thrown away.
@Test(arguments: [
  ("0.4.9", "0.4.10", true), ("0.4.10", "0.4.9", false), ("0.4.9", "0.4.9", false),
  ("9", "10", true), ("10", "9", false), ("99", "100", true), ("100", "99", false),
  ("82", "82.0", false), ("82.0", "82", false), ("82", "82.1", true), ("0", "1", true),
  ("202612290930", "202612291000", true), ("0.4.9", "82", true), ("007", "7", false),
])
func theOlderVersionIsTheLowerNumber(_ one: String, _ other: String, _ isBefore: Bool) {
  #expect(LockAsked([], openedBy: other).isOlder(than: one) == isBefore)
}

@Test(
  arguments: [
    nil, "", ".", "1..2", "abc", "4b", "1.x", "99999999999999999999", "1-2", " 7", "\u{0667}",
  ] as [String?])
func aVersionThatSaysNothingThrowsNothingAway(_ odd: String?) {
  for known in ["0", "7", "0.4.10", "100000"] {
    #expect(!LockAsked([], openedBy: known).isOlder(than: odd))
    #expect(!LockAsked([], openedBy: odd).isOlder(than: known))
  }
  #expect(!LockAsked([], openedBy: odd).isOlder(than: odd))
}
