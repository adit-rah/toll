import Testing

@testable import StageRules

@Suite struct GoingTests {
  /// However long each step takes, the new page is put there only when nothing is seen.
  @Test func aPageIsGoneBeforeTheNextComes() {
    var going = Going()
    #expect(going.pageShows == 1)
    let first = going.asked(barStays: false)
    #expect(first == .fade && going.pageShows == 0)
    // Another one asked for meanwhile waits for the same page to be gone.
    let second = going.asked(barStays: false)
    #expect(second == .wait && going.step == .fades)
    // Nothing brings it back before it's gone.
    going.drawn()
    #expect(going.step == .fades)
    going.came(barStays: false)
    #expect(going.step == .gone && going.pageShows == 0)
    going.drawn()
    #expect(going.step == .not && going.pageShows == 1)
  }

  /// Asked for while nothing is seen, there's nothing to wait for.
  @Test func askedForWhileNothingIsSeenItComesAtOnce() {
    var going = Going()
    _ = going.asked(barStays: true)
    going.came(barStays: true)
    let next = going.asked(barStays: true)
    #expect(next == .come && going.pageShows == 0)
  }

  /// It stays between two pages that have it, and once it has begun to go it comes with its page.
  @Test func theBarStaysOrGoesWithItsPage() {
    var going = Going()
    _ = going.asked(barStays: true)
    #expect(going.barShows == 1 && going.pageShows == 0)
    going.came(barStays: true)
    #expect(going.barShows == 1)
    going.drawn()
    _ = going.asked(barStays: false)
    #expect(going.barShows == 0)
    going.came(barStays: true)
    #expect(going.barShows == 0)
    going.drawn()
    #expect(going.barShows == 1)
  }

  /// Both iPhone and the clock say that a page has faded. The later one, or one from a page before,
  /// changes nothing: the next page would be put over one that still fades.
  @Test func onlyTheFirstToSayItIsGoneCounts() {
    var going = Going()
    _ = going.asked(barStays: false)
    let first = going.fade
    #expect(going.waits(for: first))
    going.came(barStays: false)
    #expect(!going.waits(for: first))
    going.drawn()
    _ = going.asked(barStays: false)
    #expect(!going.waits(for: first) && going.waits(for: going.fade))
  }
}
