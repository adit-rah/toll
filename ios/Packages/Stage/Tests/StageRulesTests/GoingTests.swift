import Testing

@testable import StageRules

@Suite struct GoingTests {
  /// However long each step takes, the old page stands whole until the next is drawn, and the next is
  /// put there only when nothing is seen.
  @Test func aPageStandsUntilTheNextIsDrawnAndIsGoneBeforeItComes() {
    var going = Going()
    #expect(going.pageShows == 1)
    going.asked(barStays: false)
    #expect(going.step == .waits && going.pageShows == 1 && going.barShows == 1)
    // Nothing brings the next one in before that's gone.
    going.comes()
    #expect(going.step == .waits)
    let drawn = going.ready()
    #expect(drawn == .fade && going.pageShows == 0)
    going.comes()
    #expect(going.step == .fades)
    let gone = going.faded(going.fade)
    #expect(gone == .come && going.pageShows == 0)
    going.comes()
    #expect(going.step == .not && going.pageShows == 1)
  }

  /// Another one asked for has to be drawn too, whenever it's asked for, and only that one comes.
  @Test func anotherOneAskedForIsDrawnFirst() {
    var going = Going()
    going.asked(barStays: false)
    going.asked(barStays: false)
    #expect(going.step == .waits && going.pageShows == 1)
    _ = going.ready()

    // While the old page fades, that goes on.
    going.asked(barStays: false)
    let gone = going.faded(going.fade)
    #expect(gone == .wait && going.step == .gone)
    let drawn = going.ready()
    #expect(drawn == .come)

    // In the moment before the page comes into sight.
    going.asked(barStays: false)
    going.comes()
    #expect(going.step == .gone && going.pageShows == 0)
    let last = going.ready()
    #expect(last == .come)
    going.comes()
    #expect(going.step == .not)
  }

  /// Drawn while the old page still fades, it waits for that.
  @Test func drawnBeforeTheOldPageIsGoneItWaits() {
    var going = Going()
    going.asked(barStays: false)
    _ = going.ready()
    going.asked(barStays: false)
    let drawn = going.ready()
    #expect(drawn == .wait && going.step == .fades)
    let gone = going.faded(going.fade)
    #expect(gone == .come)
  }

  /// It stays between two pages that have it, and once it has begun to go it comes with its page.
  @Test func theBarStaysOrGoesWithItsPage() {
    var going = Going()
    // The page asked for first never came, so its having no bar says nothing.
    going.asked(barStays: false)
    going.asked(barStays: true)
    _ = going.ready()
    #expect(going.barShows == 1 && going.pageShows == 0)
    _ = going.faded(going.fade)
    #expect(going.barShows == 1)
    going.comes()

    going.asked(barStays: false)
    _ = going.ready()
    #expect(going.barShows == 0)
    going.asked(barStays: true)
    #expect(going.barShows == 0)
    _ = going.faded(going.fade)
    _ = going.ready()
    going.comes()
    #expect(going.barShows == 1)
  }

  /// Both iPhone and the clock say that a page is drawn, and that one has faded. The later one, or one
  /// from a page before, changes nothing: the next page would be put over one that still fades.
  @Test func onlyTheFirstToSayItCounts() {
    var going = Going()
    going.asked(barStays: false)
    _ = going.ready()
    let first = going.fade
    let again = going.ready()
    #expect(again == .wait && going.step == .fades)
    _ = going.faded(first)
    let late = going.faded(first)
    #expect(late == .wait)
    going.comes()
    let afterwards = going.ready()
    #expect(afterwards == .wait && going.step == .not)
    going.asked(barStays: false)
    _ = going.ready()
    let old = going.faded(first)
    #expect(old == .wait && going.step == .fades)
  }
}
