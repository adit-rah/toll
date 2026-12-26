import Foundation
import Promises
import Testing

@testable import ShopRules

struct NightsTests {
  private let noon = date(3, 1, 12)

  @Test func thirtyNightsEarnOneAndEveryThirtyAfter() {
    var count = NightCount()
    count.add(nights(29))
    #expect(count.freeToChoose == 0 && count.toNext == 1)
    count.add(nights(30))
    #expect(count.freeToChoose == 1 && count.toNext == 30)
    count.add(nights(60))
    #expect(count.freeToChoose == 2)
  }

  @Test func theSameNightNeverCountsTwice() {
    var count = NightCount()
    count.add(nights(100))
    count.add(nights(100))
    #expect(count.count == 100)
  }

  @Test func theCountNeverGoesBackOnANewIPhoneWithNoHistory() {
    var count = NightCount()
    count.add(nights(20))
    count.add([])
    count.add(nights(5, from: 40))
    #expect(count.count == 25)
  }

  @Test func onlyNightsWithALockCount() {
    var count = NightCount()
    let night = Night(year: 2027, month: 1, day: 1)
    let skipped = NightRecord(
      night: night, planned: nil, start: .notDue, end: .notDue, version: 1)
    count.add([PastNight(night, skipped), PastNight(night.adding(1, in: calendar), nil)])
    #expect(count.count == 0)
  }

  @Test func aBadOrUnlockedNightCountsToo() {
    var count = NightCount()
    let night = Night(year: 2027, month: 1, day: 1)
    let late = NightRecord(
      night: night, planned: nil, start: .late(minutes: 50), end: .imUp, unlocks: 4, version: 1)
    count.add([PastNight(night, late)])
    #expect(count.count == 1)
  }

  @Test func choosingUsesOneUp() {
    var book = Book()
    book.nights.add(nights(30))
    let did56 = book.chooseFree(lake, friendOwes: false, at(noon))
    #expect(did56 == Held(lake, .nights))
    let did57 = book.chooseFree(rain, friendOwes: false, at(noon))
    #expect(did57 == nil)
    #expect(book.shelf.has(lake))
  }

  @Test func aFirstFriendsWindowUsesNoNights() {
    var book = Book()
    let did63 = book.chooseFree(lake, friendOwes: true, at(noon))
    #expect(did63 == Held(lake, .firstFriend))
    #expect(book.nights.used == 0)
  }

  @Test func noFreeWindowIsChosenAtNightOrTwice() {
    var book = Book()
    book.nights.add(nights(60))
    let did70 = book.chooseFree(lake, friendOwes: false, at(date(3, 1, 23)))
    #expect(did70 == nil)
    let did71 = book.chooseFree(lake, friendOwes: false, at(noon))
    #expect(did71 != nil)
    let did72 = book.chooseFree(lake, friendOwes: false, at(noon))
    #expect(did72 == nil)
  }
}
