#if canImport(StoreKit)
  import Foundation
  import ShopRules
  import StoreKit

  /// Apple's store, through StoreKit 2. Its calls are the only network the shop causes.
  public struct AppleStore: Store {
    private typealias Item = ShopRules.Product

    /// The app's id, which every product's id begins with.
    private let app: String

    public init(app: String = Bundle.main.bundleIdentifier ?? "") { self.app = app }

    private func id(_ item: Item) -> String { "\(app).\(item.key)" }

    private func item(_ productID: String) -> Item? {
      guard productID.hasPrefix(app + ".") else { return nil }
      return Item(key: String(productID.dropFirst(app.count + 1)))
    }

    private func product(_ item: Item) async -> StoreKit.Product? {
      try? await StoreKit.Product.products(for: [id(item)]).first
    }

    public func prices() async -> [String: String] {
      let ids = Item.all.map(id)
      let found = (try? await StoreKit.Product.products(for: ids)) ?? []
      var prices: [String: String] = [:]
      for product in found {
        if let item = item(product.id) { prices[item.key] = product.displayPrice }
      }
      return prices
    }

    public func buy(_ item: ShopRules.Product) async -> Bought {
      await buy(item, options: [])
    }

    public func buy(_ item: ShopRules.Product, token: UUID) async -> Bought {
      await buy(item, options: [.appAccountToken(token)])
    }

    private func buy(
      _ item: ShopRules.Product, options: Set<StoreKit.Product.PurchaseOption>
    ) async -> Bought {
      guard let product = await product(item) else { return .failed }
      do {
        switch try await product.purchase(options: options) {
        case .success(let result):
          guard case .verified(let transaction) = result else { return .failed }
          // A gift isn't finished until it's on its way, so Apple brings it back if the app dies.
          if !item.isGift { await transaction.finish() }
          return .done(receipt: Data(result.jwsRepresentation.utf8))
        case .userCancelled: return .cancelled
        case .pending: return .waiting
        @unknown default: return .failed
        }
      } catch StoreKitError.userCancelled {
        return .cancelled
      } catch {
        return .failed
      }
    }

    public func says() async -> AppleSays {
      var says = AppleSays()
      for await result in Transaction.currentEntitlements {
        guard case .verified(let one) = result, one.revocationDate == nil,
          let item = item(one.productID)
        else { continue }
        says.owned.append(item)
      }
      for await result in Transaction.all {
        guard case .verified(let one) = result, one.revocationDate != nil,
          let item = item(one.productID), !says.owned.contains(item)
        else { continue }
        says.refunded.append(item)
      }
      for await result in Transaction.unfinished {
        guard case .verified(let one) = result, let item = item(one.productID) else { continue }
        if item.isGift, one.revocationDate == nil {
          says.unsent.append(
            Unsent(
              item, receipt: Data(result.jwsRepresentation.utf8), token: one.appAccountToken,
              transaction: String(one.id)))
        } else {
          await one.finish()
        }
      }
      return says
    }

    public func restore() async -> Bool {
      do {
        try await AppStore.sync()
        return true
      } catch {
        return false
      }
    }

    public func finish(receipt: Data) async {
      // By its number: Apple may sign the same purchase again, with other bytes.
      guard let number = SignedReceipt(receipt)?.payload.transactionId else { return }
      for await result in Transaction.unfinished {
        if case .verified(let one) = result, String(one.id) == number { await one.finish() }
      }
    }

    public func gift(in receipt: Data) async -> ShopRules.Product? {
      if case .real(let item) = await check(gift: receipt) { return item }
      return nil
    }

    public func check(gift receipt: Data) async -> GiftCheck {
      guard let signed = SignedReceipt(receipt), signed.isFromApple,
        signed.payload.bundleId == app, signed.payload.revocationDate == nil
      else { return .forged }
      guard let item = item(signed.payload.productId) else { return .later }
      return item.isGift ? .real(item) : .forged
    }

    public func changes() -> AsyncStream<Void> {
      AsyncStream { changed in
        let listening = Task {
          for await result in Transaction.updates {
            if case .verified(let one) = result, item(one.productID)?.isGift == false {
              await one.finish()
            }
            changed.yield()
          }
          changed.finish()
        }
        changed.onTermination = { _ in listening.cancel() }
      }
    }
  }
#endif
