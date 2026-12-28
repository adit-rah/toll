import Foundation
import Promises
import ShopRules
import Start

/// What Apple says, whenever it says it.
extension ShopKeeper {
  func restore() async {
    book.restored = nil
    let reached = await store.restore()
    await hear()
    let found = book.own.contains { held in
      !refunds.contains(.window(held.window))
        && !(held.from == .bought && refunds.contains(.every))
    }
    book.restored = reached ? (found ? .found : .nothing) : .unreachable
    changed()
    await askPriceList()
  }

  /// What Apple says now, and what it asks.
  func refresh() async {
    // Side by side, so neither holds the other up.
    let listed = Task { await askPriceList() }
    await hear()
    await listed.value
  }

  /// What's theirs. It's on the phone, so it's never held up by the prices, which aren't.
  private func hear() async {
    asking += 1
    defer { asking -= 1 }
    let before = book
    read()
    readCloud()
    let says = await store.says()
    keep {
      for product in says.owned {
        let waited = $0.kept.waiting[product.key] != nil
        $0.bought(product)
        if waited { $0.outcome = Outcome(product, .bought) }
      }
    }
    refunds = says.refunded
    giveBack(says.owned)
    await deliver(says.unsent)
    let hasNews =
      !says.unsent.isEmpty || refunds.contains { book.kept.bought.contains($0.key) }
    if book != before || hasNews { changed() }
  }

  /// Approval can come for a window that another iPhone meanwhile took free.
  private func giveBack(_ owned: [ShopRules.Product]) {
    guard isCloudRead, let cloud else { return }
    let paid = book.paidForAfterAll(owned)
    for held in paid where cloud.drop(held) { book.giveBack(held) }
    guard !paid.isEmpty, cloud.keep(book.nights) else { return }
    let nights = book.nights
    keep { $0.kept.nights = nights }
  }

  private func askPriceList() async {
    asking += 1
    defer { asking -= 1 }
    let answer = Task {
      let prices = await store.prices()
      guard !prices.isEmpty else { return }
      book.prices = prices
      // One that comes too late for the wait below is still shown.
      changed()
    }
    _ = await soon(answer, within: pricePatience)
    changed()
  }

  func listen() {
    guard listening == nil else { return }
    listening = Task { [weak self, store] in
      await self?.refresh()
      for await _ in store.changes() { await self?.refresh() }
    }
  }

  /// Checks each gift once, keeps which window it is, and has the receipt forgotten. Until the
  /// friends' part can be told, it's asked again, so that a receipt is never dropped unchecked.
  func receive() {
    let new = gifts.filter { !checking.contains($0.id) }
    guard isCloudRead, let cloud, !new.isEmpty else { return }
    checking.formUnion(new.map(\.id))
    Task {
      for gift in new {
        guard let receipt = gift.receipt else { continue }
        var isReal = false
        switch await store.check(gift: receipt) {
        case .later: continue
        case .forged: break
        case .real(let product):
          isReal = true
          // The window is saved before the receipt goes.
          if let held = book.received(product), !cloud.keep(held) {
            book.chosen.removeAll { $0.window == held.window }
            checking.remove(gift.id)
            continue
          }
          changed()
        }
        if await send?(.friends(.checkedGift(gift.id, isReal: isReal))) != true {
          checking.remove(gift.id)
        }
      }
    }
  }
}
