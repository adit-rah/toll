import Pages
import Promises
import Testing

@testable import StageRules

private enum Setup: Feature {
  static let pages = [PageID("one"), PageID("two")]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
    Page(id, .list, title: word("\(state)"))
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  {
    state += 1
    return [.go(PageID("two"))]
  }
}

private enum Home: Feature {
  static let pages = [PageID.tonight, PageID.settings]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page { Page(id, .home) }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  {
    []
  }
}

private enum Visits: Feature {
  static let pages = [PageID.friends]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
    Page(id, .list, tab: .friends, over: PageID("one"))
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  {
    []
  }
}

@Suite struct JourneyTests {
  let now = moment(21)
  let features = FeatureList().adding(Home.self).adding(Setup.self)

  @Test func aFlowKeepsItsStateFromPageToPage() throws {
    var journey = try #require(Journey(features, at: PageID("one"), now))
    #expect(journey.tap(.tap("x"), now) == [.go(PageID("two"))])
    journey.go(PageID("two"), now)
    #expect(journey.page(now)?.title == word("1"))
    journey.back()
    #expect(journey.pageID == PageID("one"))
    #expect(journey.page(now)?.title == word("1"))
  }

  @Test func twoPagesInOneTapAreBothLeft() throws {
    var journey = try #require(Journey(features, at: .tonight, now))
    for page in ["one", "two"] { journey.go(PageID(page), now) }
    journey.follow([.back, .back], now)
    #expect(journey.pageID == .tonight)
    journey.go(PageID("one"), now)
    journey.follow([.close, .go(.settings)], now)
    #expect(journey.pageID == .settings)
    journey.back()
    #expect(journey.pageID == .tonight)
  }

  /// Whoever opened a row far down a list was at its top again after going back.
  @Test func aListIsWhereItWasLeftWhenTheyComeBack() throws {
    var journey = try #require(Journey(features, at: .tonight, now))
    journey.scrolled = 300
    journey.go(PageID("one"), now)
    #expect(journey.scrolled == 0)
    journey.scrolled = 40
    journey.go(PageID("two"), now)
    journey.back()
    #expect(journey.scrolled == 40)
    journey.back()
    #expect(journey.scrolled == 300)
    journey.go(PageID("one"), now)
    #expect(journey.scrolled == 0)
    journey.show(.tonight, now)
    #expect(journey.scrolled == 0)
  }

  /// After a night the page under the one on show was still where it had been the evening before.
  @Test func theLockLetsGoOfEveryPlaceAndNotOnlyTheOneOnShow() throws {
    var journey = try #require(Journey(features, at: .tonight, now))
    for page in [PageID.tonight, PageID("one"), PageID("two")] {
      journey.go(page, now)
      journey.scrolled = 300
    }
    journey.opensAtTheTop()
    for page in [PageID("two"), PageID("one"), .tonight] {
      #expect(journey.pageID == page && journey.scrolled == 0)
      journey.back()
    }
  }

  @Test func closeLeavesTheFlowForWhereItWasOpenedFrom() throws {
    var journey = try #require(Journey(features, at: .tonight, now))
    #expect(journey.tab == .tonight)
    journey.go(PageID("one"), now)
    journey.go(PageID("two"), now)
    journey.close()
    #expect(journey.pageID == .tonight)
    journey.close()
    journey.back()
    #expect(journey.pageID == .tonight)
  }

  @Test func aPageOverATabClosesToTheTab() throws {
    let features = features.adding(Visits.self)
    var journey = try #require(Journey(features, at: .tonight, now))
    journey.show(.friends, now)
    #expect(journey.pageID == PageID("one") && journey.tab == .friends)
    journey.close()
    #expect(journey.pageID == .friends)
    journey.show(.friends, now)
    #expect(journey.pageID == PageID("one"))
    #expect(try #require(Journey(features, at: .friends, now)).pageID == PageID("one"))
  }

  @Test func aTabStartsItsOwnStackAndAMissingPageChangesNothing() throws {
    var journey = try #require(Journey(features, at: .tonight, now))
    journey.go(PageID("nobody"), now)
    #expect(journey.pageID == .tonight)
    journey.go(PageID("one"), now)
    journey.show(.settings, now)
    #expect(journey.pageID == .settings)
    #expect(journey.tab == .settings)
    journey.back()
    #expect(journey.pageID == .settings)
    let missing = Journey(features, at: PageID("nobody"), now)
    if case .some = missing { Issue.record("started on a page nobody draws") }
  }
}
