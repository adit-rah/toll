import Pages
import Promises
import Testing

@testable import StageRules

private enum OneFeature: Feature {
  static let pages = [PageID.tonight, PageID("unlock")]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
    Page(id, .list, wayOut: id == .tonight ? nil : .close)
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  {
    []
  }
}

@Suite struct GettingStuckTests {
  let now = moment(1, 30, state: nightState)
  let features = FeatureList().adding(OneFeature.self)

  /// A widget or a row opens a page of the flow already running. Its cross has to leave it.
  @Test func closeLeavesAPageOfTheFirstFlow() throws {
    var journey = try #require(Journey(features, at: .tonight, now))
    journey.go(PageID("unlock"), now)
    journey.close()
    #expect(journey.pageID == .tonight)
  }

  @Test func aDoubleTapOpensAPageOnce() throws {
    var journey = try #require(Journey(features, at: .tonight, now))
    journey.go(PageID("unlock"), now)
    journey.go(PageID("unlock"), now)
    journey.back()
    #expect(journey.pageID == .tonight)
  }
}

/// A page that breaks a night rule must either be drawn for the night or be reported.
@Suite struct NightMisuseTests {
  let now = moment(1, 30, state: nightState)

  @Test func aDaytimePictureDoesNotEndTheNight() {
    let shop = Page(
      PageID("shop"), .view, wayOut: .close, picture: .window(.rooftops, at: TimeOfDay(12)))
    #expect(LightLevel.of(shop, now).isNight)
  }
}
