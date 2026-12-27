import Foundation
import Promises
import Testing

@testable import Start

struct SharedTests {
  @Test func linesAreSharedAsWords() {
    #expect(Shared.notes(["One", "Two"]).words == "One\nTwo")
    #expect(Shared.report(["One", "Two"]).words == "One\n\nTwo")
  }
}
