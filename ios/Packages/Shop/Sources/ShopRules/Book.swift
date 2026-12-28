import Foundation
import Promises

/// A gift being bought or paid for, until the friend's part has taken it.
public struct Giving: Codable, Sendable, Equatable {
  /// A `Product.key`.
  public let item: String
  public var friend: UUID
  /// Given to Apple with the purchase, which hands it back, so each payment names its own friend.
  public let id: UUID
  /// Apple's number for the payment, once it's been seen.
  public var transaction: String?
  /// The friend's part has it, so it's only left to finish with Apple.
  public var sent: Bool

  public init(
    _ item: Product, to friend: UUID, id: UUID, transaction: String? = nil,
    sent: Bool = false
  ) {
    self.item = item.key
    self.friend = friend
    self.id = id
    self.transaction = transaction
    self.sent = sent
  }
}

/// What's kept on this iPhone about windows. What Apple says is remembered, so it works offline.
public struct ViewKept: Codable, Sendable, Equatable {
  public var window: WindowID
  public var trial: Trial?
  public var tried: [WindowID]
  public var triedCard: WindowID?
  public var cardEnds: Date?
  /// Product keys Apple has said are theirs.
  public var bought: [String]
  public var refund: Refund?
  public var waiting: [String: Date]
  public var giving: [Giving]
  public var movingDetails: Bool
  /// This iPhone's own copy of the count, so one that's written over in iCloud comes back.
  public var nights: NightCount?
  /// Payments for gifts that found no friend, which they've put off choosing for.
  public var putOff: [String]

  public init(
    window: WindowID = .rooftops, trial: Trial? = nil, tried: [WindowID] = [],
    triedCard: WindowID? = nil, cardEnds: Date? = nil, bought: [String] = [],
    refund: Refund? = nil, waiting: [String: Date] = [:], giving: [Giving] = [],
    movingDetails: Bool = true, nights: NightCount? = nil,
    putOff: [String] = []
  ) {
    self.window = window
    self.trial = trial
    self.tried = tried
    self.triedCard = triedCard
    self.cardEnds = cardEnds
    self.bought = bought
    self.refund = refund
    self.waiting = waiting
    self.giving = giving
    self.movingDetails = movingDetails
    self.nights = nights
    self.putOff = putOff
  }

  /// A field that's missing or broken starts over, and the rest is kept.
  public init(from decoder: any Decoder) throws {
    let box = try decoder.container(keyedBy: CodingKeys.self)
    func read<T: Decodable>(_ key: CodingKeys, _ type: T.Type = T.self) -> T? {
      (try? box.decodeIfPresent(T.self, forKey: key)) ?? nil
    }
    window = read(.window) ?? .rooftops
    trial = read(.trial)
    tried = read(.tried) ?? []
    triedCard = read(.triedCard)
    cardEnds = read(.cardEnds)
    bought = read(.bought) ?? []
    refund = read(.refund)
    waiting = read(.waiting) ?? [:]
    giving = read(.giving) ?? []
    movingDetails = read(.movingDetails) ?? true
    nights = read(.nights)
    putOff = read(.putOff) ?? []
  }
}

/// Everything the shop knows: what's on this iPhone, what travels with the Apple Account, and what was
/// last heard from the store. All of the rules change one of these.
public struct Book: Sendable, Equatable {
  public var kept: ViewKept
  public var nights: NightCount
  /// Chosen for nights or for a first friend, and gifts. They travel in iCloud Keychain.
  public var chosen: [Held]
  public var prices: [String: String] = [:]
  public var outcome: Outcome?
  public var restored: Restored?
  public var downloading: [WindowID] = []

  public init(
    kept: ViewKept = .init(), nights: NightCount = .init(), chosen: [Held] = []
  ) {
    self.kept = kept
    self.nights = nights
    self.chosen = chosen
  }

  /// The first friend brings one window, once for an Apple Account.
  public var hasHadFriendWindow: Bool {
    nights.friendReturned == true || chosen.contains { $0.from == .firstFriend }
  }

  public var shelf: Shelf {
    let bought = kept.bought.compactMap(Product.init(key:)).compactMap { product -> Held? in
      if case .window(let id) = product { Held(id, .bought) } else { nil }
    }
    var held = bought
    for one in chosen where !held.contains(where: { $0.window == one.window }) { held.append(one) }
    let every = kept.bought.contains(Product.every.key)
    var shelf = Shelf(
      held: held, everyBought: every, trial: kept.trial, tried: kept.tried,
      triedCard: kept.triedCard, refund: kept.refund, waiting: kept.waiting.keys.sorted(),
      outcome: outcome, restored: restored, prices: prices, freeToChoose: nights.freeToChoose,
      nightsToNext: nights.toNext, movingDetails: kept.movingDetails, downloading: downloading)
    shelf.isFreeBack = nights.isFreeBack
    return shelf
  }

  /// What `windows.own` holds: only what they were given or paid for.
  public var own: [Held] {
    let shelf = shelf
    return Catalog.forSale.compactMap { id in
      if let one = shelf.held.first(where: { $0.window == id }) { return one }
      return shelf.everyBought ? Held(id, .bought) : nil
    }.filter { $0.window != kept.refund?.window }
  }
}
