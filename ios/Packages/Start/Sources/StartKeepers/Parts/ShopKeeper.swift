import Foundation
import FriendsPages
import Promises
import SavedFiles
import ShopRules
import ShopStore
import Start

/// The shop's part of the running app: what this person has, kept, and Apple's store behind it. The
/// rules are all in `ShopRules`.
public final class ShopKeeper: MadePart, GivingPart {
  public var changed: () -> Void = {}
  private let file: SavedStore<ViewKept>?
  private let cloud: (any Travelling)?
  private let store: any Store

  private var book = Book()
  private var isRead = false
  /// Without it the count and the given windows aren't written, so nothing is written over.
  private var isCloudRead = false
  private var tonight: ShopMoment?
  private var friendOwes = false
  private var lent: WindowID?
  private var listening: Task<Void, Never>?
  /// Gifts whose receipts are still to be checked.
  private var gifts: [FriendsNow.Present] = []
  private var checking: Set<String> = []
  /// A purchase and Apple's own news of it arrive together, and a gift goes once.
  private var delivering: Set<Data> = []
  /// Takes a command to the part it's for. Until it's wired, no gift is sold.
  private var send: ((AppCommand) async -> Bool)?

  public convenience init(_ context: PartContext) {
    #if canImport(StoreKit)
      self.init(context, store: AppleStore(), cloud: CloudKeychain())
    #else
      self.init(context, store: ClosedStore(), cloud: nil)
    #endif
  }

  public init(_ context: PartContext, store: any Store, cloud: (any Travelling)?) {
    self.store = store
    self.cloud = cloud
    file = context.kept.flatMap { SavedStore(.view, in: $0, disk: context.disk) }
  }

  // MARK: What the pages are shown

  public func fill(_ snapshot: inout Snapshot) {
    read()
    let tonight = ShopMoment(
      now: snapshot.now, lock: snapshot.lock, usual: snapshot.usual, calendar: snapshot.calendar)
    self.tonight = tonight
    friendOwes = snapshot.friendsNow.mayChooseWindow
    lent = snapshot.friendsNow.lent?.window
    keep {
      $0.settle(tonight)
    }
    count(snapshot.past)
    gifts = snapshot.friendsNow.allGifts.filter { $0.receipt != nil }
    receive()
    listen()

    let shelf = book.shelf
    snapshot.own[.shop] = shelf
    snapshot.window = book.inUse
    if let sky = book.kept.sky { snapshot.sky = sky }
    snapshot.facts[.ownWindows] = Fact(
      book.own.compactMap { held in
        OwnWindow.From(rawValue: held.from.rawValue).map { OwnWindow(held.window, from: $0) }
      }, source: .told, asOf: snapshot.now)
    offerGifts(&snapshot, tonight, shelf)
  }

  private func offerGifts(_ snapshot: inout Snapshot, _ tonight: ShopMoment, _ shelf: Shelf) {
    guard send != nil, case .open(let until) = tonight.hours,
      !snapshot.situation.contains(.veryShortNight)
    else { return }
    let prices = Catalog.forSale.compactMap { id in
      shelf.price(.gift(id)).map { WindowPrice(id, price: $0) }
    }
    snapshot.facts[.giftPrices] = Fact(prices, source: .told, asOf: snapshot.now, ends: until)
  }

  // MARK: What they ask for

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    if case .own(let asked) = command, let ask = asked.read(as: ShopAsk.self, for: "shop") {
      read()
      switch ask {
      case .seen, .later: keep { $0.seen() }
      }
      return .done
    }
    guard case .window(let asked) = command, let last = tonight else { return nil }
    read()
    let tonight = ShopMoment(now: now, lock: last.lock, usual: last.usual, calendar: last.calendar)
    switch asked {
    case .use(let id): keep { _ = $0.use(id, tonight) }
    case .tryTonight(let id): keep { _ = $0.tryTonight(id, lent: id == lent, tonight) }
    case .choseFree(let id): choose(id, tonight)
    case .movingDetails(let moves): keep { $0.kept.movingDetails = moves }
    case .setSky(let sky): keep { $0.kept.sky = sky }
    case .buy(let item): await buy(item, tonight)
    case .restore: await restore()
    }
    return .done
  }

  public func forget() {
    listening?.cancel()
    listening = nil
    book = Book()
    (isRead, isCloudRead) = (false, false)
    (gifts, checking) = ([], [])
  }

  /// Gives this part the way to the part that carries gifts, and takes any that are waiting.
  public func give(through send: @escaping (AppCommand) async -> Bool) async {
    self.send = send
    read()
    receive()
    await deliver(await store.says().unsent)
  }

  private func choose(_ id: WindowID, _ tonight: ShopMoment) {
    // Chosen only once it's saved: a failure mustn't use up the free one.
    guard isCloudRead, let cloud else { return }
    var next = book
    guard let held = next.chooseFree(id, friendOwes: friendOwes, tonight), cloud.keep(held),
      cloud.keep(next.nights)
    else { return }
    book = next
    write()
  }

  // MARK: Apple

  private func buy(_ item: ShopItem, _ tonight: ShopMoment) async {
    guard tonight.isOpen, let product = Product(item) else { return }
    if case .giftWindow(_, let friend) = item {
      guard send != nil else { return }
      // Written first, so a gift paid for still finds its friend if the app dies.
      keep { $0.kept.giving.append(Giving(product, to: friend)) }
    }
    switch await store.buy(product) {
    case .done:
      if product.isGift {
        await deliver(await store.says().unsent)
      } else {
        keep {
          $0.bought(product)
          $0.outcome = Outcome(product, .bought)
        }
      }
    case .cancelled:
      keep {
        if let last = $0.kept.giving.lastIndex(where: { $0.item == product.key }) {
          $0.kept.giving.remove(at: last)
        }
      }
    case .waiting:
      keep {
        $0.kept.waiting[product.key] = tonight.now
        $0.outcome = Outcome(product, .waiting)
      }
    case .failed:
      keep { $0.outcome = Outcome(product, .failed) }
    }
    changed()
  }

  private func restore() async {
    book.restored = nil
    let reached = await store.restore()
    await refresh()
    let found = !book.own.isEmpty
    book.restored = reached ? (found ? .found : .nothing) : .unreachable
    changed()
  }

  /// What Apple says now, and what it asks.
  func refresh() async {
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

  private func listen() {
    guard listening == nil else { return }
    listening = Task { [weak self, store] in
      await self?.refresh()
      for await _ in store.changes() { await self?.refresh() }
    }
  }

  private func deliver(_ unsent: [Unsent]) async {
    guard let send else { return }
    for one in unsent where delivering.insert(one.receipt).inserted {
      defer { delivering.remove(one.receipt) }
      guard case .gift(let window) = one.item,
        let giving = book.kept.giving.first(where: { $0.item == one.item.key }),
        await send(.friends(.give(window, receipt: one.receipt, to: giving.friend)))
      else { continue }
      await store.finish(receipt: one.receipt)
      keep {
        if let at = $0.kept.giving.firstIndex(of: giving) { $0.kept.giving.remove(at: at) }
      }
    }
  }

  /// Checks each gift once, keeps which window it is, and has the receipt forgotten. With no way to
  /// reach the friends' part it waits, so that a receipt is never dropped unchecked.
  private func receive() {
    let new = gifts.filter { !checking.contains($0.id) }
    guard isCloudRead, let cloud, let send, !new.isEmpty else { return }
    checking.formUnion(new.map(\.id))
    Task {
      for gift in new {
        guard let receipt = gift.receipt else { continue }
        switch await store.gift(in: receipt) {
        case .later: continue
        case .forged: _ = await send(.friends(.checkedGift(gift.id, isReal: false)))
        case .real(let product):
          // The window is saved before the receipt goes.
          if let held = book.received(product), !cloud.keep(held) {
            book.chosen.removeAll { $0.window == held.window }
            checking.remove(gift.id)
            continue
          }
          if !(await send(.friends(.checkedGift(gift.id, isReal: true)))) {
            checking.remove(gift.id)
          }
        }
        changed()
      }
    }
  }

  // MARK: Keeping

  private func read() {
    if !isRead, let file {
      switch file.read() {
      case .nothing: isRead = true
      case .value(let kept), .part(let kept, _): (book.kept, isRead) = (kept, true)
      case .shut, .newer, .unreadable: break
      }
    }
    if !isCloudRead { readCloud() }
  }

  private func readCloud() {
    guard let found = cloud?.read() else { return }
    (book.nights, book.chosen, isCloudRead) = (found.nights, found.chosen, true)
  }

  private func count(_ past: [PastNight]) {
    guard isCloudRead, let cloud else { return }
    var nights = book.nights
    nights.add(past)
    if nights != book.nights, cloud.keep(nights) { book.nights = nights }
  }

  private func keep(_ change: (inout Book) -> Void) {
    let before = book.kept
    change(&book)
    if book.kept != before { write() }
  }

  private func write() {
    // A file that couldn't be read is never written over.
    if isRead { file?.write(book.kept) }
  }
}
