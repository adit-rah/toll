import Foundation
import StoreKit
import TollCore

#if os(iOS)
  import UIKit
#endif

/// Legacy Edition and Monthly (D163, P-4). StoreKit is the only network the app uses (spec §2).
/// This adapter only reports what StoreKit said (`StoreReading`, `PurchaseOutcome`); TollCore
/// decides what it lets lock and what the person is told.
public enum Purchase {
  /// Both products, whose prices are set in App Store Connect only (docs/apple-setup.md, D34).
  static let ids = StoreProduct.allCases.map(\.rawValue)

  /// The App Store's localized prices and Monthly's period, or what kept them: an empty answer or
  /// StoreKit's error. One price without the other still shows.
  public static func prices() async -> Result<StorePrices, StoreProblem> {
    do {
      let products = try await Product.products(for: ids)
      guard !products.isEmpty else { return .failure(StoreProblem(stage: .lookup)) }
      var prices = StorePrices()
      for product in products {
        switch StoreProduct(rawValue: product.id) {
        case .legacy: prices.legacy = product.displayPrice
        case .monthly:
          prices.monthly = product.displayPrice
          prices.period = product.subscription.flatMap { period($0.subscriptionPeriod) }
        case nil: break
        }
      }
      return .success(prices)
    } catch {
      return .failure(StoreProblem(stage: .lookup, detail: describe(error)))
    }
  }

  private static func period(_ period: Product.SubscriptionPeriod) -> StorePrices.Period? {
    let unit: StorePrices.Period.Unit
    switch period.unit {
    case .day: unit = .day
    case .week: unit = .week
    case .month: unit = .month
    case .year: unit = .year
    @unknown default: return nil
    }
    return StorePrices.Period(value: period.value, unit: unit)
  }

  private static func product(_ which: StoreProduct) async -> Result<Product, StoreProblem> {
    do {
      guard let product = try await Product.products(for: [which.rawValue]).first else {
        return .failure(StoreProblem(stage: .lookup))
      }
      return .success(product)
    } catch {
      return .failure(StoreProblem(stage: .lookup, detail: describe(error)))
    }
  }

  /// Every verified current entitlement, Monthly's status, and whether Legacy Edition's latest
  /// transaction was refunded. Unverified transactions are left out: they prove nothing.
  public static func read() async -> StoreReading {
    var entitlements: [StoreReading.Entitlement] = []
    for await result in Transaction.currentEntitlements {
      if case .verified(let transaction) = result { entitlements.append(entry(transaction)) }
    }
    return StoreReading(
      entitlements: entitlements, monthly: await monthly(), refunded: await refunded())
  }

  /// Legacy Edition refunded or revoked, by its latest verified transaction: the only answer that
  /// lowers it (D163). Refunded current entitlements simply vanish from the list.
  private static func refunded() async -> Set<String> {
    let id = StoreProduct.legacy.rawValue
    guard case .verified(let transaction)? = await Transaction.latest(for: id),
      transaction.revocationDate != nil
    else { return [] }
    return [id]
  }

  private static func entry(_ transaction: Transaction) -> StoreReading.Entitlement {
    StoreReading.Entitlement(
      product: transaction.productID, expires: transaction.expirationDate,
      revoked: transaction.revocationDate != nil, upgraded: transaction.isUpgraded)
  }

  /// Monthly's latest status from the App Store. No transaction for it is `.none`; anything that
  /// can't be asked or verified is `.unknown`, which ends nothing.
  /// Monthly's latest status from the App Store, asked by the subscription group: the latest
  /// transaction's, else the product's. `.none` only when the App Store answers that this Apple
  /// Account never subscribed (an empty list of statuses): a missing local transaction alone (a
  /// hiccup, a phone not synced yet) is `.unknown`, which ends nothing. Anything that can't be
  /// asked or verified is `.unknown` too.
  private static func monthly() async -> StoreReading.Monthly {
    let latest = await Transaction.latest(for: StoreProduct.monthly.rawValue)
    var group: String?
    if case .verified(let transaction)? = latest { group = transaction.subscriptionGroupID }
    if latest != nil, group == nil { return .unknown }
    if group == nil, case .success(let product) = await self.product(.monthly) {
      group = product.subscription?.subscriptionGroupID
    }
    guard let group else { return .unknown }
    do {
      let statuses = try await Product.SubscriptionInfo.status(for: group)
      if statuses.isEmpty { return .none }
      for status in statuses {
        guard case .verified(let current) = status.transaction,
          current.productID == StoreProduct.monthly.rawValue,
          case .verified(let info) = status.renewalInfo,
          let state = renewalState(status.state)
        else { continue }
        return .status(
          StoreReading.Status(
            renewal: state, expires: current.expirationDate,
            graceUntil: info.gracePeriodExpirationDate, willRenew: info.willAutoRenew,
            signed: max(info.signedDate, current.signedDate)))
      }
      return .unknown
    } catch {
      return .unknown
    }
  }

  private static func renewalState(_ state: Product.SubscriptionInfo.RenewalState)
    -> StoreReading.Renewal?
  {
    switch state {
    case .subscribed: .subscribed
    case .inGracePeriod: .inGracePeriod
    case .inBillingRetryPeriod: .inBillingRetry
    case .expired: .expired
    case .revoked: .revoked
    default: nil
    }
  }

  /// Reports what StoreKit said; `StoreProblem` decides what the person is told. A verified
  /// purchase comes back with its transaction, so the state has it even before StoreKit's lists.
  public static func buy(_ which: StoreProduct) async -> (
    outcome: PurchaseOutcome, bought: StoreReading.Entitlement?
  ) {
    let product: Product
    switch await self.product(which) {
    case .success(let found): product = found
    case .failure(let problem): return (.problem(problem), nil)
    }
    do {
      let result = try await product.purchase()
      switch result {
      case .success(.verified(let transaction)):
        await transaction.finish()
        return (.purchased, entry(transaction))
      case .success(.unverified(_, let error)):
        return (.problem(StoreProblem(stage: .verification, detail: describe(error))), nil)
      case .userCancelled:
        return (.cancelled, nil)
      case .pending:
        return (.pending, nil)
      @unknown default:
        return (.problem(StoreProblem(stage: .purchase, detail: String(describing: result))), nil)
      }
    } catch StoreKitError.networkError(let error) {
      return (.problem(StoreProblem(stage: .network, detail: describe(error))), nil)
    } catch {
      return (.problem(StoreProblem(stage: .purchase, detail: describe(error))), nil)
    }
  }

  /// Asks the App Store for this Apple Account's purchases, then reads them. A sync that fails
  /// still reads what the phone already has; `RestoreOutcome` decides what the person is told.
  public static func restore() async -> (reading: StoreReading, sync: StoreSync) {
    let sync: StoreSync
    do {
      try await AppStore.sync()
      sync = .answered
    } catch StoreKitError.userCancelled {
      sync = .cancelled
    } catch {
      sync = .failed(StoreProblem(stage: .restore, detail: describe(error)))
    }
    return (await read(), sync)
  }

  /// The localized words and the case, since StoreKit's localized text alone is often generic.
  private static func describe(_ error: Error) -> String {
    let words = error.localizedDescription
    let raw = String(describing: error)
    return words == raw ? words : "\(words) (\(raw))"
  }

  /// What finishes outside the app's own flow: Ask to Buy approvals, renewals, cancellations,
  /// billing problems, refunds, another phone. Each is followed by a fresh reading.
  public static func watch(_ onChange: @escaping @Sendable (StoreReading) async -> Void) async {
    for await result in Transaction.updates {
      if case .verified(let transaction) = result { await transaction.finish() }
      await onChange(await read())
    }
  }

  #if os(iOS)
    /// Apple's own sheet for the subscription: cancel, change, or fix a payment (D163). Whatever
    /// the person did there reaches Dusk by the reading the caller takes after it closes.
    @MainActor
    public static func manageSubscriptions() async {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      guard
        let scene = scenes.first(where: { $0.activationState == .foregroundActive })
          ?? scenes.first
      else { return }
      try? await AppStore.showManageSubscriptions(in: scene)
    }
  #endif
}
