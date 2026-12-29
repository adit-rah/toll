import Foundation
import Promises
import Testing

@testable import ShopRules

private func locked(_ now: Date) -> ShopMoment {
  at(now, open(Span(lock: date(1, 4, 23, 10), unlock: date(1, 5, 7)), .due))
}

@Suite struct ShopBreakerRules {
  @Test func aSecondRefundLeavesTheWindowOnScreenUntilMorning() {
    var book = Book()
    book.bought(.window(lake))
    book.bought(.window(rain))
    _ = book.use(lake, at(date(1, 4, 12)))
    let night = locked(date(1, 4, 23, 30))
    book.refunded(.window(lake), night)
    book.refunded(.window(rain), night)
    #expect(book.inUse == lake)
  }

  @Test func everyWindowBoughtAfterARefundIsTheirsAtOnce() {
    var book = Book()
    book.bought(.window(lake))
    let noon = at(date(1, 4, 12))
    _ = book.use(lake, noon)
    book.refunded(.window(lake), noon)
    book.bought(.every)
    #expect(book.shelf.ownership(lake, at: noon.now) == .owned)
    #expect(book.own.map(\.window).contains(lake))
  }

  @Test func aRefundedWindowIsNoLongerSaidToBeTheirs() {
    var book = Book()
    book.bought(.window(lake))
    book.outcome = Outcome(.window(lake), .bought)
    book.refunded(.window(lake), at(date(1, 4, 12)))
    #expect(book.shelf.outcome != Outcome(.window(lake), .bought))
  }

  /// Several hundred made-up weeks. Whatever happens while apps are locked, the picture stays.
  @Test func thePictureNeverChangesWhileAppsAreLocked() {
    var found: [String] = []
    for seed in 1...600 {
      var state = UInt64(seed) &* 0x9E37_79B9_7F4A_7C15
      func roll(_ n: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int((state >> 33) % UInt64(n))
      }
      let ids = [lake, rain, WindowID(rawValue: "train")]
      var book = Book()
      var day = 4
      var steps: [String] = []
      for _ in 0..<12 {
        day += 1
        let noon = at(date(1, day, 12))
        let night = at(
          date(1, day, 23, 30),
          open(Span(lock: date(1, day, 23, 10), unlock: date(1, day + 1, 7)), .due))
        var shown: WindowID?
        for moment in [noon, night] {
          if moment.lock.isNight {
            book.settle(moment)
            shown = book.inUse
          }
          for _ in 0..<3 {
            let id = ids[roll(3)]
            let name = id.rawValue
            switch roll(7) {
            case 0:
              book.bought(.window(id))
              steps.append("buy \(name)")
            case 1:
              book.bought(.every)
              steps.append("buy every")
            case 2:
              book.refunded(.window(id), moment)
              steps.append("refund \(name)")
            case 3:
              book.refunded(.every, moment)
              steps.append("refund every")
            case 4:
              _ = book.use(id, moment)
              steps.append("use \(name)")
            case 5:
              _ = book.tryTonight(id, lent: false, moment)
              steps.append("try \(name)")
            default:
              _ = book.received(.gift(id))
              steps.append("gift \(name)")
            }
            if let shown, book.inUse != shown, found.isEmpty {
              found.append(
                "seed \(seed): \(shown.rawValue) became \(book.inUse.rawValue): \(steps)")
            }
          }
          steps.append(moment.lock.isNight ? "| morning" : "| locked")
        }
      }
    }
    #expect(found == [])
  }

  /// Every five minutes of both clock-change weeks, for late, early and day sleepers.
  @Test func theShopIsClosedFromAnHourBeforeEveryUsualLockUntilUnlock() {
    let lives: [(TimeOfDay, TimeOfDay)] = [
      (TimeOfDay(22), TimeOfDay(7)), (TimeOfDay(2, 30), TimeOfDay(10)),
      (TimeOfDay(9), TimeOfDay(17)), (TimeOfDay(12, 30), TimeOfDay(20)),
      (TimeOfDay(0, 15), TimeOfDay(8)),
    ]
    var found: [String] = []
    for (lock, unlock) in lives {
      let hours = UsualHours(every: .init(lock: lock, unlock: unlock))
      for start in [date(3, 11, 12), date(11, 4, 12)] {
        for step in 0..<(6 * 288) {
          let now = start.addingTimeInterval(Double(step) * 300)
          let first = Night(containing: now, in: calendar)
          let small = calendar.component(.hour, from: now) < 5
          let closed =
            small
            || (-2...2).contains { offset in
              guard
                let span = first.adding(offset, in: calendar)
                  .span(lock: lock, unlock: unlock, in: calendar)
              else { return false }
              return now >= span.lock.addingTimeInterval(-3600) && now < span.unlock
            }
          if at(now, open(), usual: hours).isOpen == closed, found.count < 5 {
            found.append("lock \(lock.minutes) at \(now): open is \(closed)")
          }
        }
      }
    }
    #expect(found == [])
  }
}
