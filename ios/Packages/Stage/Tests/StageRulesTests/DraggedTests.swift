import Testing

@testable import StageRules

@Suite("Where a dragged page is")
struct DraggedTests {
  private func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.01 }

  @Test func itFollowsTheFingerFromWhereItStood() {
    var page = Dragged()
    page.take(width: 393, at: 10)
    #expect(page.across == 0)
    page.follow(6)
    page.follow(120)
    #expect(page.across == 120 && page.seen(at: 11) == 120)
  }

  @Test func letGoTooSoonItGoesBackAndEndsThere() {
    var page = Dragged()
    page.take(width: 393, at: 10)
    page.follow(100)
    page.fallBack(for: 0.2, at: 11)
    #expect(page.across == 0 && near(page.seen(at: 11), 100))
    let way = stride(from: 11.0, through: 11.2, by: 0.02).map { page.seen(at: $0) }
    #expect(zip(way, way.dropFirst()).allSatisfy { $0 > $1 })
    #expect(near(page.seen(at: 11.2), 0) && page.seen(at: 20) == 0)
  }

  /// Let go and begun again at once: it jumped to its place, and from there to the finger.
  @Test func takenAgainOnItsWayBackItGoesOnFromWhereItIsSeen() {
    var page = Dragged()
    page.take(width: 393, at: 10)
    page.follow(100)
    page.fallBack(for: 0.2, at: 11)
    let seen = page.seen(at: 11.03)
    #expect(seen > 5 && seen < 95)
    page.take(width: 393, at: 11.03)
    #expect(near(page.across, seen))
    page.follow(30)
    #expect(near(page.across, seen + 30) && near(page.seen(at: 15), seen + 30))
  }

  /// The next drag back begins while the page of the last one is still coming.
  @Test func takenAsItStillComesInItGoesOnFromThere() {
    var page = Dragged(comingFrom: -250, width: 393, for: 0.35, at: 10)
    #expect(page.across == 0 && near(page.seen(at: 10), -250) && near(page.seen(at: 10.35), 0))
    let seen = page.seen(at: 10.05)
    #expect(seen < 0 && seen > -250)
    page.take(width: 393, at: 10.05)
    page.follow(12)
    #expect(near(page.across, seen + 12))
  }

  @Test func manyDragsInARowLeaveNothingBehind() {
    var page = Dragged()
    for time in stride(from: 0.0, to: 1, by: 0.05) {
      page.take(width: 393, at: time)
      page.follow(40)
      page.fallBack(for: 0.2, at: time + 0.03)
    }
    #expect(page.across == 0 && page.seen(at: 1.5) == 0)
  }
}
