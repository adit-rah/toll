import Messages
import Promises
import StartKeepers
import Testing

/// A tap that opens a page nobody drew does nothing, so every page anything opens is one the app has.
struct PageNamesTests {
  private let registered = Set(Walked.features.flatMap { $0.pages })

  @Test func everyPageAMessageOpensIsOneTheAppHas() {
    let opened = Set(MessagePage.allCases.map(\.id)).union(Recipe.all.map(\.opens))
    #expect(Set(opened.subtracting(registered).map(\.rawValue)) == [])
  }

  /// The home page's cards and lines, and every other button on every page.
  @Test func everyPageAPageOpensIsOneTheAppHas() {
    #expect(Set(Walked.everything().opens.subtracting(registered).map(\.rawValue)) == [])
  }
}
