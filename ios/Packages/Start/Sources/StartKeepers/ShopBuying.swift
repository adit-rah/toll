import Foundation
import FriendsPages
import Promises
import ShopRules

/// Paying, giving and choosing: everything that ends with a window going to someone.
extension ShopKeeper {
  /// False when nothing was chosen.
  func choose(_ id: WindowID, _ tonight: ShopMoment) async -> Bool {
    // Read again: another iPhone may have used the free one since this one last looked.
    guard isCloudRead, let cloud, cloud.read() != nil else { return unsaved(.window(id)) }
    readCloud()
    // Two iPhones that iCloud hasn't brought together yet can each take one with the same nights.
    // Nothing on either can know, so both keep theirs.
    var next = book
    guard let held = next.chooseFree(id, friendOwes: friendOwes, tonight) else { return false }
    // Chosen only once it's saved: a failure mustn't use up the free one.
    guard cloud.keep(held), cloud.keep(next.nights) else { return unsaved(.window(id)) }
    book = next
    keep { $0.kept.nights = next.nights }
    write()
    if friendOwes { _ = await send?(.friends(.choseWindow)) }
    return true
  }

  private func unsaved(_ product: Product) -> Bool {
    book.outcome = Outcome(product, .unsaved)
    changed()
    return false
  }

  func buy(_ item: ShopItem, _ tonight: ShopMoment) async {
    guard !isBuying, tonight.isOpen, let product = Product(item) else { return }
    read()
    guard !book.isAwaited(product) else { return }
    isBuying = true
    defer { isBuying = false }
    if case .giftWindow(let window, let friend) = item {
      await buyGift(product, window, to: friend, tonight)
    } else {
      switch await store.buy(product) {
      case .done:
        refunds.removeAll { $0 == product }
        keep {
          $0.bought(product)
          $0.outcome = Outcome(product, .bought)
        }
      case .cancelled: break
      case .waiting:
        keep {
          $0.kept.waiting[product.key] = tonight.now
          $0.outcome = Outcome(product, .waiting)
        }
      case .failed: keep { $0.outcome = Outcome(product, .failed) }
      }
    }
    changed()
  }

  private func buyGift(
    _ product: Product, _ window: WindowID, to friend: UUID, _ tonight: ShopMoment
  ) async {
    guard send != nil else { return }
    news = nil
    let giving = Giving(product, to: friend, id: newToken())
    book.expect(giving)
    // Who it's for is on disk before any money moves.
    guard write() else {
      book.kept.giving.removeAll { $0.id == giving.id }
      news = GiftNews(window, to: friend, .unsaved)
      return
    }
    switch await store.buy(product, token: giving.id) {
    case .done(let receipt):
      await deliver(await store.says().unsent, paid: (receipt, giving.id))
    case .cancelled: keep { $0.kept.giving.removeAll { $0.id == giving.id } }
    case .waiting: news = GiftNews(window, to: friend, .waiting)
    case .failed: news = GiftNews(window, to: friend, .failed)
    }
  }

  func window(_ unsent: Unsent) -> WindowID? {
    if case .gift(let id) = unsent.item { id } else { nil }
  }

  /// Apple's number for a payment.
  func number(_ unsent: Unsent) -> String {
    unsent.transaction ?? unsent.receipt.base64EncodedString()
  }

  /// Each payment goes to the friend written down for it. `paid` is the purchase just made, for a
  /// receipt that comes back without what was given to Apple with it.
  func deliver(_ unsent: [Unsent], paid: (receipt: Data, id: UUID)? = nil) async {
    read()
    guard let send, isRead else { return }
    for one in unsent {
      let payment = number(one)
      guard let window = window(one), delivering.insert(payment).inserted else { continue }
      defer { delivering.remove(payment) }
      let entry = book.kept.giving.firstIndex { giving in
        giving.transaction == payment || giving.id == one.token
          || paid.map { $0.receipt == one.receipt && $0.id == giving.id } == true
      }
      guard let entry else {
        strand(one)
        continue
      }
      var giving = book.kept.giving[entry]
      giving.transaction = payment
      keep { $0.kept.giving[entry] = giving }
      if !giving.sent {
        guard await send(.friends(.give(window, receipt: one.receipt, to: giving.friend))) else {
          if friendsKnown, !friends.contains(giving.friend) { strand(one) }
          continue
        }
        news = GiftNews(window, to: giving.friend, .sent)
        keep {
          if let at = $0.kept.giving.firstIndex(where: { $0.id == giving.id }) {
            $0.kept.giving[at].sent = true
          }
        }
      }
      await finish(one)
    }
  }

  private func strand(_ one: Unsent) {
    guard !stranded.contains(where: { number($0) == number(one) }) else { return }
    stranded.append(one)
    changed()
  }

  /// The payment is used up: Apple is told, and nothing about it is kept.
  private func finish(_ one: Unsent) async {
    await store.finish(receipt: one.receipt)
    stranded.removeAll { number($0) == number(one) }
    keep {
      $0.kept.giving.removeAll { $0.transaction == number(one) }
      $0.kept.putOff.removeAll { $0 == number(one) }
    }
  }

  func keepStranded() async {
    guard let one = stranded.first, let window = window(one), isCloudRead, let cloud,
      !book.shelf.isAwaited(window)
    else { return }
    isStrandedUnsaved = false
    if let held = book.received(.gift(window)), !cloud.keep(held) {
      book.chosen.removeAll { $0.window == held.window }
      isStrandedUnsaved = true
      changed()
      return
    }
    // Kept first and finished after. If the app dies between, Apple brings the payment back, and it
    // could then be given to a friend as well: nothing here remembers that it was kept.
    await finish(one)
    changed()
  }

  func giveStranded(to friend: UUID) async {
    guard let one = stranded.first, let window = window(one) else { return }
    let payment = number(one)
    let giving = Giving(one.item, to: friend, id: one.token ?? newToken(), transaction: payment)
    let before = book.kept.giving
    book.kept.giving.removeAll { $0.transaction == payment }
    book.kept.giving.append(giving)
    isStrandedUnsaved = !write()
    guard !isStrandedUnsaved else {
      book.kept.giving = before
      changed()
      return
    }
    stranded.removeAll { number($0) == payment }
    await deliver([one])
    changed()
  }
}
