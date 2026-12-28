import Foundation
import Promises

/// What a purchase came to.
public enum Bought: Sendable, Equatable {
  /// Apple has the money. A gift comes with its signed receipt and waits to be finished.
  case done(receipt: Data)
  case cancelled
  case waiting
  case failed
}

/// What Apple says is theirs and what it has taken back.
public struct AppleSays: Sendable, Equatable {
  public var owned: [Product]
  public var refunded: [Product]
  /// Gifts paid for and not yet finished, with their receipts.
  public var unsent: [Unsent]

  public init(owned: [Product] = [], refunded: [Product] = [], unsent: [Unsent] = []) {
    self.owned = owned
    self.refunded = refunded
    self.unsent = unsent
  }
}

public struct Unsent: Sendable, Equatable {
  public let item: Product
  public let receipt: Data

  /// What was given to Apple with the purchase.
  public let token: UUID?
  /// Apple's number for the payment.
  public let transaction: String?

  public init(_ item: Product, receipt: Data, token: UUID? = nil, transaction: String? = nil) {
    self.item = item
    self.receipt = receipt
    self.token = token
    self.transaction = transaction
  }
}

/// What a gift's receipt turned out to be.
public enum GiftCheck: Sendable, Equatable {
  /// Apple signed it for this app, and hasn't taken it back.
  case real(Product)
  /// Signed by Apple for something this version doesn't know, or it can't be told yet: kept until it
  /// can.
  case later
  case forged
}

/// Apple's store, as the shop needs it.
public protocol Store: Sendable {
  /// By `Product.key`, as Apple writes them. Empty when the store can't be reached.
  func prices() async -> [String: String]
  func buy(_ product: Product) async -> Bought
  /// The same, with something Apple hands back on every account of this purchase.
  func buy(_ product: Product, token: UUID) async -> Bought
  func says() async -> AppleSays
  /// Asks Apple again. False when it can't be asked.
  func restore() async -> Bool
  /// The gift has been taken by the part that sends it.
  func finish(receipt: Data) async
  func gift(in receipt: Data) async -> Product?
  func check(gift receipt: Data) async -> GiftCheck
  /// Comes each time a purchase changes by itself: approved, refunded or from another iPhone.
  func changes() -> AsyncStream<Void>
}

extension Store {
  public func buy(_ product: Product, token: UUID) async -> Bought { await buy(product) }

  public func check(gift receipt: Data) async -> GiftCheck {
    await gift(in: receipt).map(GiftCheck.real) ?? .forged
  }
}

/// A store that sells nothing, where Apple's isn't there.
public struct ClosedStore: Store {
  public init() {}
  public func prices() async -> [String: String] { [:] }
  public func buy(_ product: Product) async -> Bought { .failed }
  public func says() async -> AppleSays { AppleSays() }
  public func restore() async -> Bool { false }
  public func finish(receipt: Data) async {}
  public func gift(in receipt: Data) async -> Product? { nil }
  public func check(gift receipt: Data) async -> GiftCheck { .later }
  public func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}
