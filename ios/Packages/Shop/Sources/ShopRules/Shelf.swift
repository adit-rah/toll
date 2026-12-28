import Foundation
import Promises

/// A window someone has, and how they came by it.
public struct Held: Codable, Sendable, Equatable {
  public enum From: String, Codable, Sendable { case bought, nights, firstFriend, gift }
  public let window: WindowID
  public let from: From

  public init(_ window: WindowID, _ from: From) {
    self.window = window
    self.from = from
  }
}

public struct Trial: Codable, Sendable, Equatable {
  public let window: WindowID
  public let until: Date
  /// What comes back.
  public let before: WindowID
  /// A friend lent it, so it isn't this person's one try.
  public let lent: Bool

  public init(window: WindowID, until: Date, before: WindowID, lent: Bool = false) {
    self.window = window
    self.until = until
    self.before = before
    self.lent = lent
  }
}

/// A window Apple took back the money for. It stays until `leaves`.
public struct Refund: Codable, Sendable, Equatable {
  public let window: WindowID
  public let leaves: Date

  public init(window: WindowID, leaves: Date) {
    self.window = window
    self.leaves = leaves
  }
}

/// What came of the last purchase, until it has been seen.
public struct Outcome: Codable, Sendable, Equatable {
  public enum Kind: String, Codable, Sendable { case bought, waiting, failed, unsaved }
  /// A `Product.key`.
  public let item: String
  public let kind: Kind

  public init(_ item: Product, _ kind: Kind) {
    self.item = item.key
    self.kind = kind
  }
}

public enum Restored: String, Codable, Sendable { case found, nothing, unreachable }

/// Everything the shop's pages are given.
public struct Shelf: Codable, Sendable, Equatable {
  public var held: [Held]
  public var everyBought: Bool
  public var trial: Trial?
  public var tried: [WindowID]
  /// Tried last night and not bought, until the card is closed.
  public var triedCard: WindowID?
  public var refund: Refund?
  /// `Product.key`s a parent or bank has yet to approve.
  public var waiting: [String]
  public var outcome: Outcome?
  public var restored: Restored?
  /// Apple's prices as Apple writes them, by `Product.key`. Empty until the store has answered.
  public var prices: [String: String]
  /// Free windows earned by nights and not yet chosen.
  public var freeToChoose: Int
  /// The free one to choose is one that was given back, not one that nights just earned.
  public var isFreeBack = false
  public var nightsToNext: Int
  public var movingDetails: Bool
  public var downloading: [WindowID]
  /// A gift that was paid for and has no friend to go to.
  public var stranded: WindowID?
  /// Keeping it or giving it again couldn't be saved. It's still there.
  public var isStrandedUnsaved = false

  public init(
    held: [Held] = [], everyBought: Bool = false, trial: Trial? = nil, tried: [WindowID] = [],
    triedCard: WindowID? = nil, refund: Refund? = nil, waiting: [String] = [],
    outcome: Outcome? = nil, restored: Restored? = nil, prices: [String: String] = [:],
    freeToChoose: Int = 0, nightsToNext: Int = 30, movingDetails: Bool = true,
    downloading: [WindowID] = [], stranded: WindowID? = nil
  ) {
    self.held = held
    self.everyBought = everyBought
    self.trial = trial
    self.tried = tried
    self.triedCard = triedCard
    self.refund = refund
    self.waiting = waiting
    self.outcome = outcome
    self.restored = restored
    self.prices = prices
    self.freeToChoose = freeToChoose
    self.nightsToNext = nightsToNext
    self.movingDetails = movingDetails
    self.downloading = downloading
    self.stranded = stranded
  }

  public func ownership(_ id: WindowID, at now: Date) -> Ownership {
    if Catalog.free.contains(id) { return .free }
    if let refund, refund.window == id { return .refunded }
    if held.contains(where: { $0.window == id }) || everyBought && Catalog.forSale.contains(id) {
      return .owned
    }
    // Before a try: what's already asked for isn't offered again.
    if isAwaited(id) { return .waitingForApproval }
    if let trial, trial.window == id, now < trial.until { return .trying(until: trial.until) }
    return .notOwned
  }

  /// Free and theirs. What's on trial or refunded isn't.
  public func has(_ id: WindowID) -> Bool {
    Catalog.free.contains(id) || held.contains { $0.window == id }
      || everyBought && Catalog.forSale.contains(id)
  }

  public var missing: [WindowID] { Catalog.forSale.filter { !has($0) } }

  /// Its purchase, or every window's, waits to be approved: it isn't taken free, bought or given.
  public func isAwaited(_ id: WindowID) -> Bool {
    waiting.contains(Product.window(id).key) || waiting.contains(Product.every.key)
  }

  /// What can be taken as a free one.
  public var choosable: [WindowID] { missing.filter { !isAwaited($0) } }

  public func price(_ product: Product) -> String? { prices[product.key] }
}

extension OwnKey where Value == Shelf {
  public static var shop: Self { .init("shop") }
}

/// What a page asks of the shop that's about the pages themselves.
public enum ShopAsk: Codable, Sendable, Equatable {
  /// The last outcome has been seen.
  case seen
  /// A window is being looked at with no prices to show.
  case prices
  /// "Choose later", on the free window or a gift with no friend.
  case later
  case keepGift
  case giveGift(to: UUID)
}
