import Foundation
import Pages
import Promises
import ShopPages
import Testing

@testable import TryPages

@MainActor @Suite struct ShopScenarioTests {
  private func page(_ name: String) throws -> Page {
    let scenario = try #require(Scenario(name))
    let now = StandInApp(scenario, clock: { Date(timeIntervalSince1970: 1_800_000_000) }).snapshot()
    let id = scenario.page
    return ShopFeature.page(id, ShopFeature.start(id, now), now)
  }

  @Test func eachStateOfTheShopCanBePictured() throws {
    #expect(try page("page-windows+shop").title?.text == "Windows")
    #expect(try page("page-window-view+for-sale").main?.id == "try")
    #expect(try page("page-window-view+owned").others.isEmpty)
    #expect(try page("page-window-every+shop").main?.id == "buy-every")
    #expect(try page("page-window-view+approval").main == nil)
    let unpriced = try page("page-windows+no-prices")
    #expect("\(unpriced.parts)".contains("App Store"))
    #expect(try page("page-windows+shop+2230").main?.id == "ok")
    #expect(try page("page-windows-restored+restored").title?.text == "Your windows are back.")
  }
}
