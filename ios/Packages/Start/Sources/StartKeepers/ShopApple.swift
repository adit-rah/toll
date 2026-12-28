import Foundation
import Promises
import ShopRules

/// What Apple says, whenever it says it.
extension ShopKeeper {
  func restore() async {
    book.restored = nil
    let reached = await store.restore()
    await refresh()
    let found = !book.own.isEmpty
    book.restored = reached ? (found ? .found : .nothing) : .unreachable
    changed()
  }

  /// What Apple says now, and what it asks.
  func refresh() async {
    asking += 1
    defer { asking -= 1 }
    read()
    readCloud()
    let prices = await store.prices()
    if !prices.isEmpty { book.prices = prices }
    let says = await store.says()
    let tonight = tonight
    keep {
      for product in says.owned {
        let waited = $0.kept.waiting[product.key] != nil
        $0.bought(product)
        if waited { $0.outcome = Outcome(product, .bought) }
      }
      if let tonight { for product in says.refunded { $0.refunded(product, tonight) } }
    }
    await deliver(says.unsent)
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
