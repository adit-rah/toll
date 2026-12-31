import Foundation
import Pages
import Promises
import ScreenCheck
import ShopRules
import StandIns
import Testing
import Words

@testable import ShopPages

private let lake = WindowID(rawValue: "lake")
private let prices = Dictionary(
  uniqueKeysWithValues: Product.all.map { ($0.key, $0 == .every ? "$6.99" : "$1.99") })

/// A weekday at this clock time, for someone who locks at 11:10 pm.
private func moment(_ hour: Int, _ minute: Int = 0, _ shelf: (inout Shelf) -> Void = { _ in })
  -> Snapshot
{
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  let date = { (day: Int, h: Int, m: Int) in
    calendar.date(from: DateComponents(year: 2027, month: 1, day: day, hour: h, minute: m))
      ?? .distantPast
  }
  let week = (1...7).map { ($0, UsualHours.Hours(lock: .init(23, 10), unlock: .init(7))) }
  var now = Snapshot(
    now: date(4, hour, minute), calendar: calendar,
    lock: LockStatus(
      .open, span: Span(lock: date(4, 23, 10), unlock: date(5, 7, 0)), apps: 6,
      unlocksLeft: nil, version: 1),
    usual: UsualHours(byWeekday: Dictionary(uniqueKeysWithValues: week)), sky: .toronto)
  var held = Shelf(prices: prices, nightsToNext: 12)
  shelf(&held)
  now.own[.shop] = held
  return now
}

private func page(_ id: PageID, _ now: Snapshot, _ state: ShopFeature.State = .init()) -> Page {
  ShopFeature.page(id, state, now)
}

private func said(_ page: Page) -> [String] { page.sentences }

@Suite struct ShopPagesTests {
  @Test func withNoPricesTheMessageIsFirstAndTheWindowsStayTiles() {
    var now = moment(21)
    var shelf = Shelf(prices: [:], nightsToNext: 12)
    shelf.freeToChoose = 0
    now.own[.shop] = shelf
    let shown = page(.windows, now)
    #expect(shown.parts.first == .note(ShopWords().cantReach))
    for part in shown.parts {
      if case .windows(_, _, _, let showing) = part { #expect(showing == .grid) }
    }
  }

  @Test func theWordsFollowTheRules() {
    #expect(WordCheck.findings(in: ShopWords.self) == [])
  }

  @Test func theShopSaysWhatThePictureSays() {
    let shop = page(.windows, moment(12))
    #expect(shop.title?.text == "Windows")
    #expect(shop.lead?.text == "Change the view behind your evening.")
    let all = said(shop)
    for line in [
      "Free", "Rooftops", "In use", "Open sea", "Plain sky", "One-time purchase", "Mountain lake",
      "$1.99", "Orbit", "Your next free one comes after 12 more nights.",
      "Every window", "$6.99 once", "Moving details", "Restore purchase",
    ] {
      #expect(all.contains(line), "\(line)")
    }
  }

  @Test func closedFromAnHourBeforeTheLock() {
    for id in ShopFeature.pages where id != .restoredWindows {
      let shut = page(id, moment(22, 10))
      #expect(shut.title?.text == "Windows are closed until 7:00\u{a0}am.")
      #expect(shut.lead?.text == "You can change yours, or buy one, in the morning.")
      #expect(shut.main?.label.text == "OK" && shut.parts.isEmpty)
    }
    #expect(page(.windows, moment(22, 9)).title?.text == "Windows")
  }

  @Test func noPriceAtNightOrAfterAVeryShortOne() {
    var short = moment(12)
    short.situation = .veryShortNight
    for state in [ShopFeature.State(), .init(window: lake)] {
      for id in ShopFeature.pages {
        #expect(!said(page(id, short, state)).contains { $0.contains("$") })
        #expect(!said(page(id, moment(23), state)).contains { $0.contains("$") })
      }
    }
  }

  @Test func oneWindowOffersATryAndItsPrice() {
    let view = page(.windowView, moment(12), .init(window: lake))
    #expect(view.title?.text == "Mountain lake")
    #expect(view.lead?.text == "Someone rows home as the light goes down.")
    #expect(view.main?.label.text == "Try it tonight")
    #expect(view.others.map(\.label.text) == ["Buy for $1.99"])
    #expect(view.picture == .window(lake, at: TimeOfDay(22)))
  }

  @Test func aTriedWindowCantBeTriedAgain() {
    let view = page(.windowView, moment(12) { $0.tried = [lake] }, .init(window: lake))
    #expect(view.main == nil)
    #expect(view.others.map(\.id) == ["buy"])
  }

  @Test func theMorningAfterATry() {
    let shop = page(.windows, moment(8) { $0.triedCard = lake })
    #expect(said(shop).contains("You tried Mountain lake last night."))
    #expect(said(shop).contains("You’re back to Rooftops."))
    #expect(shop.lead == nil)
    var state = ShopFeature.State()
    let steps = ShopFeature.tap(
      .tap("buy-tried"), on: .windows, &state, moment(8) { $0.triedCard = lake })
    #expect(steps == [.send(.window(.buy(.window(lake))))])
  }

  @Test func boughtWaitingAndUnfinishedEachHaveTheirScreen() {
    let state = ShopFeature.State(window: lake)
    let bought = moment(12) {
      $0.held = [Held(lake, .bought)]
      $0.outcome = Outcome(.window(lake), .bought)
    }
    let done = page(.windowView, bought, state)
    #expect(done.title?.text == "Mountain lake is yours.")
    #expect(done.lead?.text == "On every iPhone that uses your Apple Account.")
    #expect(done.main?.label.text == "Use it now")
    #expect(done.others.map(\.label.text) == ["Keep Rooftops"])
    let waiting = page(
      .windowView, moment(12) { $0.outcome = Outcome(.window(lake), .waiting) }, state)
    #expect(waiting.lead?.text == "Waiting for approval. It shows up here by itself.")
    let failed = page(
      .windowView, moment(12) { $0.outcome = Outcome(.window(lake), .failed) }, state)
    #expect(failed.title?.text == "iPhone didn’t finish the purchase.")
    #expect(failed.main?.label.text == "Try again")
    #expect(failed.others.map(\.label.text) == ["Not now"])
  }

  @Test func refundedDownloadingAndRestoredEachSaySo() {
    let state = ShopFeature.State(window: lake)
    let refunded = moment(12) {
      $0.refund = Refund(window: lake, leaves: .distantFuture)
    }
    #expect(said(page(.windows, refunded)).contains("Apple refunded Mountain lake."))
    #expect(
      page(.windowView, refunded, state).lead?.text == "It stays until morning, then Rooftops.")
    let orbit = WindowID(rawValue: "orbit")
    let getting = moment(12) {
      $0.held = [Held(orbit, .bought)]
      $0.downloading = [orbit]
    }
    let page35 = page(.windowView, getting, .init(window: orbit))
    #expect(page35.title?.text == "Getting Orbit")
    #expect(page35.lead?.text == "Rooftops stays until it’s ready.")
    let nothing = page(.restoredWindows, moment(23) { $0.restored = .nothing })
    #expect(nothing.title?.text == "Nothing to restore.")
  }

  @Test func everyWindowNamesWhatIsMissing() {
    let every = page(.everyWindow, moment(12))
    #expect(every.title?.text == "Every window")
    #expect(
      every.lead?.text
        == "The six you don’t have, and every one we add later. You pay once.")
    #expect(said(every).contains("Everything that helps you sleep is free, with or without this."))
    #expect(every.main?.label.text == "Buy for $6.99")
    #expect(every.others.map(\.label.text) == ["Not now"])
  }

  @Test func choosingTheFreeOneAsksTwiceAndTellsFriendsOnce() {
    var now = moment(8) { $0.freeToChoose = 1 }
    let earned = page(.freeWindow, now)
    #expect(earned.title?.text == "Choose a window to keep.")
    #expect(said(earned).contains("This offer doesn’t end."))
    #expect(earned.others.map(\.label.text) == ["Choose later"])
    var state = ShopFeature.State()
    #expect(ShopFeature.tap(.choose("keep-one", "lake"), on: .freeWindow, &state, now) == [])
    #expect(page(.freeWindow, now, state).main?.label.text == "Keep Mountain lake")
    #expect(
      ShopFeature.tap(.tap("keep"), on: .freeWindow, &state, now)
        == [.send(.window(.choseFree(lake)))])
    now.friendsNow.mayChooseWindow = true
    #expect(
      ShopFeature.tap(.tap("keep"), on: .freeWindow, &state, now)
        == [.send(.window(.choseFree(lake)))])
  }

  @Test func nothingIsWrongOnAnyPage() {
    let busy = Moments.all.map { moment -> Snapshot in
      var now = moment
      now.own[.shop] = Shelf(
        triedCard: lake, prices: prices, freeToChoose: 1, nightsToNext: 30)
      return now
    }
    #expect(Robot(ShopFeature.self).faults == [])
    #expect(Robot(ShopFeature.self, at: busy).faults == [])
  }
}

/// Grouped as two blocks of tiles and a row, buying and restoring go where they did.
@Test func everyWindowAndRestoreGoWhereTheyDid() {
  let now = moment(12)
  var state = ShopFeature.State()
  #expect(
    ShopFeature.tap(.choose("every", "every"), on: .windows, &state, now).last
      == .go(.everyWindow))
  #expect(
    ShopFeature.tap(.tap("restore"), on: .windows, &state, now)
      == [.send(.window(.restore)), .go(.restoredWindows)])
}
