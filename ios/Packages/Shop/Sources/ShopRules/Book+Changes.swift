import Foundation
import Promises

/// The little of the night the shop is told.
public struct ShopMoment: Sendable {
  public let now: Date
  public let lock: LockStatus
  public let usual: UsualHours?
  public let calendar: Calendar

  public init(now: Date, lock: LockStatus, usual: UsualHours?, calendar: Calendar) {
    self.now = now
    self.lock = lock
    self.usual = usual
    self.calendar = calendar
  }

  public var hours: ShopHours {
    Opening.hours(at: now, lock: lock, usual: usual, calendar: calendar)
  }

  public var isOpen: Bool { if case .open = hours { true } else { false } }

  var nextUnlock: Date {
    Opening.nextUnlock(after: now, lock: lock, usual: usual, calendar: calendar)
  }
}

extension Book {
  /// What time alone changes. A picture never changes while apps are locked.
  public mutating func settle(_ tonight: ShopMoment) {
    let now = tonight.now
    kept.waiting = kept.waiting.filter {
      now.timeIntervalSince($0.value) < Numbers.waitsForApproval
    }
    if let ends = kept.cardEnds, now >= ends { (kept.triedCard, kept.cardEnds) = (nil, nil) }
    guard !tonight.lock.isNight else { return }
    if let trial = kept.trial, now >= trial.until {
      kept.trial = nil
      if !shelf.has(trial.window) {
        // What was up before may have been refunded since.
        let mine = shelf.has(trial.before) || kept.refund?.window == trial.before
        if kept.window == trial.window { kept.window = mine ? trial.before : .rooftops }
        if !trial.lent {
          kept.triedCard = trial.window
          kept.cardEnds = trial.until.addingTimeInterval(Numbers.triedCardLasts)
        }
      }
    }
    if let refund = kept.refund, now >= refund.leaves {
      kept.refund = nil
      if kept.window == refund.window, !shelf.has(refund.window) { kept.window = .rooftops }
    }
  }

  /// Refused while apps are locked, and for a window that isn't theirs.
  public mutating func use(_ id: WindowID, _ tonight: ShopMoment) -> Bool {
    settle(tonight)
    guard !tonight.lock.isNight, shelf.has(id) else { return false }
    kept.window = id
    kept.trial = nil
    return true
  }

  /// Once for each window, from the tap until apps unlock, while the shop is open. A friend's loan
  /// sells nothing, so it works until the lock and isn't the one try.
  public mutating func tryTonight(_ id: WindowID, lent: Bool, _ tonight: ShopMoment) -> Bool {
    settle(tonight)
    guard !tonight.lock.isNight, !shelf.has(id), Catalog.forSale.contains(id),
      lent || tonight.isOpen && !kept.tried.contains(id)
    else { return false }
    let before = kept.trial?.before ?? kept.window
    kept.trial = Trial(
      window: id, until: tonight.nextUnlock, before: before, lent: lent)
    kept.window = id
    if !lent, !kept.tried.contains(id) { kept.tried.append(id) }
    kept.triedCard = nil
    return true
  }

  /// A free window: the first friend's when one is owed, else one that nights have earned. The same
  /// window can't be taken twice.
  public mutating func chooseFree(
    _ id: WindowID, friendOwes: Bool, _ tonight: ShopMoment
  ) -> Held? {
    let friendOwes = friendOwes && !hasHadFriendWindow
    guard tonight.isOpen, Catalog.forSale.contains(id), !shelf.has(id),
      !shelf.isAwaited(id), friendOwes || nights.freeToChoose > 0
    else { return nil }
    let held = Held(id, friendOwes ? .firstFriend : .nights)
    if !friendOwes { nights.used += 1 }
    chosen.append(held)
    outcome = Outcome(.window(id), .bought)
    return held
  }

  /// Apple says it's theirs.
  public mutating func bought(_ product: Product) {
    guard !product.isGift else { return }
    if !kept.bought.contains(product.key) { kept.bought.append(product.key) }
    kept.waiting[product.key] = nil
    // What came of an earlier try is no longer so.
    if outcome?.item == product.key, outcome?.kind != .bought { outcome = nil }
    if case .every = product { kept.refund = nil }
    if case .window(let id) = product {
      if kept.refund?.window == id { kept.refund = nil }
      if kept.triedCard == id { kept.triedCard = nil }
    }
  }

  /// Whether Apple has yet to say yes to what this would sell again.
  public func isAwaited(_ product: Product) -> Bool {
    switch product {
    case .window(let id), .gift(let id): shelf.isAwaited(id)
    case .every: kept.waiting[product.key] != nil
    }
  }

  /// What was taken free and has since been paid for. The free one is theirs to choose again.
  public func paidForAfterAll(_ owned: [Product]) -> [Held] {
    chosen.filter {
      ($0.from == .nights || $0.from == .firstFriend) && owned.contains(.window($0.window))
    }
  }

  public mutating func giveBack(_ held: Held) {
    chosen.removeAll { $0.window == held.window }
    nights.returned = (nights.returned ?? 0) + 1
    if held.from == .firstFriend { nights.friendReturned = true }
  }

  /// Apple took the money back. The window stays until the next unlock.
  public mutating func refunded(_ product: Product, _ tonight: ShopMoment) {
    guard !product.isGift, kept.bought.contains(product.key) else { return }
    kept.bought.removeAll { $0 == product.key }
    if outcome?.item == product.key { outcome = nil }
    let ids: [WindowID] =
      if case .window(let id) = product { [id] } else { Catalog.forSale }
    // Only the one on screen has anything to wait for.
    if let inUse = ids.first(where: { $0 == kept.window && !shelf.has($0) }) {
      kept.refund = Refund(window: inUse, leaves: tonight.nextUnlock)
    } else if case .window(let id) = product, !shelf.has(id),
      // Never in place of the one on screen, which would change the picture at once.
      kept.refund.map({ $0.window != kept.window }) ?? true
    {
      kept.refund = Refund(window: id, leaves: tonight.nextUnlock)
    }
  }

  /// A gift about to be bought. The oldest try that Apple never answered for makes room.
  public mutating func expect(_ giving: Giving) {
    kept.giving.append(giving)
    if kept.giving.count > Numbers.giftsRemembered,
      let old = kept.giving.firstIndex(where: { $0.transaction == nil })
    {
      kept.giving.remove(at: old)
    }
  }

  /// A gift whose receipt Apple signed. Only what it is gets kept, nothing about who gave it.
  public mutating func received(_ product: Product) -> Held? {
    guard case .gift(let id) = product, Catalog.forSale.contains(id),
      !chosen.contains(where: { $0.window == id })
    else { return nil }
    let held = Held(id, .gift)
    chosen.append(held)
    return held
  }

  /// The window that can be drawn now.
  public var inUse: WindowID {
    let id = kept.window
    let shelf = shelf
    let mine = shelf.has(id) || kept.trial?.window == id || kept.refund?.window == id
    return mine ? id : .rooftops
  }

  /// Seen: nothing that was closed is shown again.
  public mutating func seen() {
    outcome = nil
    restored = nil
    (kept.triedCard, kept.cardEnds) = (nil, nil)
  }
}
