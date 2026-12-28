import Foundation
import Promises
import Testing

@testable import ShopRules

struct BookTests {
  private let noon = date(1, 4, 12)
  private let nextNoon = date(1, 5, 12)

  @Test func aTrialLastsUntilAppsUnlockAndThenTheOldWindowReturns() {
    var book = Book(kept: ViewKept(window: .openSea))
    let did13 = book.tryTonight(lake, lent: false, at(noon))
    #expect(did13)
    #expect(book.inUse == lake)
    #expect(book.shelf.ownership(lake, at: noon) == .trying(until: date(1, 5, 7)))
    book.settle(at(date(1, 5, 6, 59)))
    #expect(book.inUse == lake)
    book.settle(at(nextNoon))
    #expect(book.inUse == .openSea)
    #expect(book.shelf.triedCard == lake)
    #expect(book.shelf.ownership(lake, at: nextNoon) == .notOwned)
  }

  @Test func eachWindowCanBeTriedOnce() {
    var book = Book()
    let did26 = book.tryTonight(lake, lent: false, at(noon))
    #expect(did26)
    book.settle(at(nextNoon))
    let did28 = book.tryTonight(lake, lent: false, at(nextNoon))
    #expect(!did28)
    let did29 = book.tryTonight(rain, lent: false, at(nextNoon))
    #expect(did29)
  }

  @Test func nothingIsTriedOnceTheShopHasClosed() {
    var book = Book()
    let did34 = book.tryTonight(lake, lent: false, at(date(1, 4, 22, 30)))
    #expect(!did34)
  }

  @Test func aLoanSellsNothingSoItWorksAfterClosingAndIsNotTheOneTry() {
    var book = Book()
    let did39 = book.tryTonight(lake, lent: true, at(date(1, 4, 22, 30)))
    #expect(did39)
    book.settle(at(nextNoon))
    #expect(book.shelf.tried.isEmpty && book.shelf.triedCard == nil)
  }

  @Test func theTriedCardIsGoneADayLaterOrWhenClosed() {
    var book = Book()
    _ = book.tryTonight(lake, lent: false, at(noon))
    book.settle(at(nextNoon))
    var closed = book
    closed.seen()
    #expect(closed.shelf.triedCard == nil)
    book.settle(at(date(1, 6, 8)))
    #expect(book.shelf.triedCard == nil)
  }

  @Test func boughtDuringATrialStays() {
    var book = Book()
    _ = book.tryTonight(lake, lent: false, at(noon))
    book.bought(.window(lake))
    book.settle(at(nextNoon))
    #expect(book.inUse == lake)
    #expect(book.shelf.triedCard == nil)
  }

  @Test func aPictureNeverChangesWhileAppsAreLocked() {
    var book = Book()
    let locked = open(
      Span(lock: date(1, 4, 23, 10), unlock: date(1, 5, 7)),
      .locked(.init(since: date(1, 4, 23, 10))))
    let did69 = book.use(.openSea, at(date(1, 5, 1), locked))
    #expect(!did69)
    _ = book.tryTonight(lake, lent: false, at(noon))
    book.settle(at(date(1, 6, 1), locked))
    #expect(book.inUse == lake)
  }

  @Test func onlyWhatIsTheirsCanBeUsed() {
    var book = Book()
    let did77 = book.use(lake, at(noon))
    #expect(!did77)
    let did78 = book.use(.plainSky, at(noon))
    #expect(did78)
    book.bought(.window(lake))
    let did80 = book.use(lake, at(noon))
    #expect(did80)
  }

  @Test func everyWindowMeansAllSixAndTheOnesStillToCome() {
    var book = Book()
    book.bought(.every)
    #expect(book.shelf.missing.isEmpty)
    #expect(book.own.map(\.window) == Catalog.forSale)
  }

  @Test func aRefundedWindowStaysUntilMorningThenRooftops() {
    var book = Book()
    book.bought(.window(lake))
    _ = book.use(lake, at(noon))
    book.refunded(.window(lake), at(date(1, 4, 20)))
    #expect(book.shelf.ownership(lake, at: date(1, 4, 20)) == .refunded)
    #expect(book.inUse == lake)
    #expect(book.own.isEmpty)
    book.settle(at(date(1, 5, 6)))
    #expect(book.inUse == lake)
    book.settle(at(nextNoon))
    #expect(book.inUse == .rooftops)
    #expect(book.shelf.ownership(lake, at: nextNoon) == .notOwned)
  }

  @Test func aRefundOfSomethingNeverHeardOfChangesNothing() {
    var book = Book()
    book.refunded(.window(lake), at(noon))
    #expect(book.kept.refund == nil)
  }

  @Test func waitingForApprovalIsSaidForAFewDays() {
    var book = Book()
    book.kept.waiting = [Product.window(lake).key: noon]
    #expect(book.shelf.ownership(lake, at: noon) == .waitingForApproval)
    book.settle(at(date(1, 8, 12)))
    #expect(book.shelf.ownership(lake, at: date(1, 8, 12)) == .notOwned)
  }

  @Test func aGiftNamesTheWindowAndNothingElse() {
    var book = Book()
    let did121 = book.received(.gift(lake))
    #expect(did121 == Held(lake, .gift))
    let did122 = book.received(.gift(lake))
    #expect(did122 == nil)
    let did123 = book.received(.window(rain))
    #expect(did123 == nil)
    #expect(book.own == [Held(lake, .gift)])
  }

  @Test func giftsOnANewIPhoneNeedNothingButWhatTravels() {
    let new = Book(chosen: [Held(lake, .gift)])
    #expect(new.shelf.has(lake))
  }

  @Test func savedDataWithABrokenFieldKeepsTheRest() throws {
    let json = #"{"window":"lake","tried":7,"bought":["window.lake"]}"#
    let kept = try JSONDecoder().decode(ViewKept.self, from: Data(json.utf8))
    #expect(kept.window == lake && kept.bought == ["window.lake"] && kept.tried.isEmpty)
    #expect(kept.movingDetails)
  }

  @Test func theProductKeysNeverChange() {
    #expect(
      Product.all.map(\.key) == [
        "window.lake", "window.rain", "window.train", "window.snow", "window.wing",
        "window.orbit", "window.every", "gift.lake", "gift.rain", "gift.train", "gift.snow",
        "gift.wing", "gift.orbit",
      ])
  }
}
