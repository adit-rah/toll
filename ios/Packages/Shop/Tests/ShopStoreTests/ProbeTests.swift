#if canImport(StoreKitTest)
  import Foundation
  import ShopRules
  import StoreKit
  import StoreKitTest
  import Testing

  @testable import ShopStore

  @Suite(.serialized) struct ProbeTests {
    @Test func theTestStoreSellsOutsideAnApp() async throws {
      let file = URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../../../Shop.storekit").standardized
      let session = try SKTestSession(contentsOf: file)
      session.disableDialogs = true
      session.clearTransactions()
      let store = AppleStore(app: "com.advan.toll")
      let prices = await store.prices()
      #expect(prices.count == 13, "\(prices)")
      let bought = await store.buy(.window(.init(rawValue: "lake")))
      #expect(bought != .failed, "\(bought)")
      let says = await store.says()
      #expect(!says.owned.isEmpty, "\(says)")
    }
  }
#endif
