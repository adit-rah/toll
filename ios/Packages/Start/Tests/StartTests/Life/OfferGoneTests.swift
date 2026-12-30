import Foundation
import Promises
import Testing

/// A yes or a skip for an offer that isn't offered any more changes nothing, and the next page says
/// so. A "not now" is taken as one, so nothing has failed.
@MainActor @Suite(.serialized) struct OfferGoneTests {
  @Test(arguments: ["accept", "keep", "skip"]) func theyreToldOnlyWhatDidntGoThrough(_ tap: String)
    async
  {
    let life = await OfferLife.evening([22.5], month: 3, day: 3)
    let someone = life.someone
    let was = someone.status.span
    // The event is taken out of the calendar, and the page hasn't been drawn since.
    await life.calendarChanges(to: [])
    await someone.tap(tap)
    await someone.host.settled()
    #expect(someone.status.span == was)
    #expect(life.words.contains("That didn’t go through.") == (tap != "keep"), "\(life.words)")
  }
}
