import Foundation
import FriendsPages
import HomePages
import Promises
import SavedFiles
import ShopPages
import ShopRules
import ShopStore
import Start

/// The shop's part of the running app: what this person has, kept, and Apple's store behind it. The
/// rules are all in `ShopRules`.
public final class ShopKeeper: MadePart, GivingPart {
  /// The name the shop's own pages send under.
  public let part = "shop"
  public var changed: () -> Void = {}
  private let file: (any Storing<ViewKept>)?
  let cloud: (any Travelling)?
  let store: any Store

  var book = Book()
  var isRead = false
  /// Without it the count and the given windows aren't written, so nothing is written over.
  var isCloudRead = false
  /// This iPhone knows of nights that iCloud doesn't have yet.
  private var isCloudBehind = false
  var tonight: ShopMoment?
  /// Apple's sheet takes a moment to come up, and a second tap meanwhile mustn't pay again.
  var isBuying = false
  /// What Apple has taken back and no page has been told of. A refund is dealt with when the night is
  /// known, at the moment of the next page, and never with the night an older one was drawn in.
  var refunds: [ShopRules.Product] = []
  /// Prices are waited for this long. What's theirs never waits for them.
  let pricePatience: Duration
  var friendOwes = false
  /// Who can be given to. Only trusted while the friends' list is here and read.
  var friends: Set<UUID> = []
  var friendsKnown = false
  private var lent: WindowID?
  var listening: Task<Void, Never>?
  /// How many times Apple is being asked right now.
  var asking = 0
  /// Gifts whose receipts are still to be checked.
  var gifts: [FriendsNow.Present] = []
  var checking: Set<String> = []
  /// A purchase and Apple's own news of it arrive together, and a gift goes once.
  var delivering: Set<String> = []
  /// Payments for gifts that have no friend to go to, until their buyer says what to do.
  var stranded: [Unsent] = []
  var news: GiftNews?
  /// Choosing for one of those couldn't be saved.
  var isStrandedUnsaved = false
  /// Takes a command to the part it's for. Until it's wired, no gift is sold.
  var send: ((AppCommand) async -> Bool)?

  public convenience init(_ context: PartContext) {
    #if canImport(StoreKit)
      self.init(context, store: AppleStore(), cloud: CloudKeychain())
    #else
      self.init(context, store: ClosedStore(), cloud: nil)
    #endif
  }

  let newToken: () -> UUID

  public init(
    _ context: PartContext, store: any Store, cloud: (any Travelling)?,
    newToken: @escaping () -> UUID = Tokens.random, pricePatience: Duration = .seconds(10)
  ) {
    self.pricePatience = pricePatience
    self.newToken = newToken
    self.store = store
    self.cloud = cloud
    file = context.kept.flatMap { context.files.open(.view, in: $0, format: Format()) }
  }

  // MARK: What the pages are shown

  public func fill(_ snapshot: inout Snapshot) {
    read()
    let tonight = ShopMoment(
      now: snapshot.now, lock: snapshot.lock, usual: snapshot.usual, calendar: snapshot.calendar)
    self.tonight = tonight
    friendOwes = snapshot.friendsNow.mayChooseWindow
    lent = snapshot.friendsNow.lent?.window
    let now = snapshot.friendsNow
    friendsKnown = now.place == .here
    friends = Set((now.friends + now.toCheck).map(\.id))
    keep {
      for product in refunds { $0.refunded(product, tonight) }
      $0.settle(tonight)
    }
    // Until the file is read, what was bought isn't known.
    if isRead { refunds = [] }
    count(snapshot.past)
    gifts = snapshot.friendsNow.allGifts.filter { $0.receipt != nil }
    receive()
    listen()
    // Deleting everything also forgets that their first friend already brought one.
    if book.hasHadFriendWindow { snapshot.friendsNow.mayChooseWindow = false }

    var shelf = book.shelf
    shelf.stranded = stranded.first.flatMap(window)
    shelf.isStrandedUnsaved = shelf.stranded != nil && isStrandedUnsaved
    snapshot.own[.shop] = shelf
    snapshot.window = book.inUse
    snapshot.facts[.ownWindows] = Fact(
      book.own.compactMap { held in
        OwnWindow.From(rawValue: held.from.rawValue).map { OwnWindow(held.window, from: $0) }
      }, source: .told, asOf: snapshot.now)
    offerGifts(&snapshot, tonight, shelf)
    if let news { snapshot.facts[.giftNews] = Fact(news, source: .told, asOf: snapshot.now) }
    askAboutStranded(&snapshot, tonight)
  }

  /// On the home screen by day, until they choose or put it off.
  private func askAboutStranded(_ snapshot: inout Snapshot, _ tonight: ShopMoment) {
    guard case .open(let until) = tonight.hours, let one = stranded.first, let id = window(one),
      !book.kept.putOff.contains(number(one)),
      snapshot.facts.value(.homeQuestion, at: snapshot.now) == nil
    else { return }
    let end = until ?? snapshot.now.addingTimeInterval(86400)
    let message = Message(
      id: "gift-unsent", rank: .question, title: ShopFeature.unsentTitle(id),
      shows: DateInterval(start: snapshot.now, end: max(end, snapshot.now)), topics: [.windows],
      opens: .giftUnsent)
    snapshot.facts[.homeQuestion] = Fact(message, source: .told, asOf: snapshot.now, ends: until)
  }

  private func offerGifts(_ snapshot: inout Snapshot, _ tonight: ShopMoment, _ shelf: Shelf) {
    guard send != nil, case .open(let until) = tonight.hours,
      !snapshot.situation.contains(.veryShortNight)
    else { return }
    let prices = Catalog.forSale.compactMap { id in
      shelf.isAwaited(id) ? nil : shelf.price(.gift(id)).map { WindowPrice(id, price: $0) }
    }
    snapshot.facts[.giftPrices] = Fact(prices, source: .told, asOf: snapshot.now, ends: until)
  }

  // MARK: What they ask for

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    if case .own(let asked) = command, let ask = asked.read(as: ShopAsk.self, for: part) {
      read()
      switch ask {
      case .seen: keep { $0.seen() }
      case .prices: askForPrices()
      case .later:
        keep {
          $0.seen()
          if let one = stranded.first { $0.kept.putOff.append(number(one)) }
        }
      case .keepGift: await keepStranded()
      case .giveGift(let friend): await giveStranded(to: friend)
      }
      return .done
    }
    guard case .window(let asked) = command else { return nil }
    read()
    // A window can be used before any page has been drawn: nothing is known to be locked then.
    switch asked {
    case .use(let id): return use(id, at: now) ? .done : nil
    // Not taken is told as a failure, so nothing counts it as chosen.
    case .choseFree(let id) where Catalog.free.contains(id): return use(id, at: now) ? .done : nil
    // The settings' part keeps the sky.
    case .setSky: return nil
    case .movingDetails(let moves): keep { $0.kept.movingDetails = moves }
    case .restore: await restore()
    case .tryTonight(let id):
      guard let tonight = moment(at: now) else { return nil }
      keep { _ = $0.tryTonight(id, lent: id == lent, tonight) }
    case .choseFree(let id):
      guard let tonight = moment(at: now), await choose(id, tonight) else { return nil }
    case .buy(let item):
      guard let tonight = moment(at: now) else { return nil }
      await buy(item, tonight)
    }
    return .done
  }

  /// Apple couldn't be reached at the start, so it's asked again as they look around. The page
  /// doesn't wait for it, and nothing is asked while an answer is still on its way.
  private func askForPrices() {
    guard book.prices.isEmpty, asking == 0 else { return }
    asking += 1
    Task {
      await refresh()
      asking -= 1
    }
  }

  /// The night as last shown, at the time of the tap.
  private func moment(at now: Date) -> ShopMoment? {
    tonight.map { ShopMoment(now: now, lock: $0.lock, usual: $0.usual, calendar: $0.calendar) }
  }

  /// False when it wasn't taken: apps are locked, it isn't theirs, or a newer version's file says
  /// which one is up.
  private func use(_ id: WindowID, at now: Date) -> Bool {
    guard isRead else { return false }
    let shown =
      moment(at: now)
      ?? ShopMoment(
        now: now, lock: LockStatus(.open, span: nil, apps: 0, unlocksLeft: nil, version: 0),
        usual: nil, calendar: .current)
    var isTaken = false
    keep { isTaken = $0.use(id, shown) }
    return isTaken
  }

  public func forget() {
    listening?.cancel()
    listening = nil
    book = Book()
    (isRead, isCloudRead, isCloudBehind) = (false, false, false)
    (gifts, checking) = ([], [])
    (stranded, news, friends, friendsKnown) = ([], nil, [], false)
    isStrandedUnsaved = false
    isBuying = false
    refunds = []
  }

  /// Gives this part the way to the part that carries gifts, and takes any that are waiting.
  public func give(through send: @escaping (AppCommand) async -> Bool) async {
    self.send = send
    read()
    receive()
    await deliver(await store.says().unsent)
  }

  // MARK: Keeping

  func read() {
    if !isRead, let file {
      switch file.read() {
      // A damaged one starts over. Writing it keeps the old bytes beside the new.
      case .nothing, .unreadable: isRead = true
      case .value(let kept), .part(let kept, _): (book.kept, isRead) = (kept, true)
      case .shut, .newer: break
      }
      if let nights = book.kept.nights { book.nights.merge(nights) }
    }
    if !isCloudRead { readCloud() }
  }

  func readCloud() {
    guard let found = cloud?.read() else { return }
    var nights = found.nights
    nights.merge(book.nights)
    isCloudBehind = nights != found.nights
    (book.nights, book.chosen, isCloudRead) = (nights, found.chosen, true)
  }

  /// iCloud Keychain is opened only when there's something new to write: a page is filled on every
  /// tap, and opening it takes time.
  private func count(_ past: [PastNight]) {
    guard isCloudRead, let cloud else { return }
    var known = book.nights
    known.add(past)
    guard isCloudBehind || known != book.nights, let found = cloud.read() else { return }
    // Another iPhone may have counted since this one last looked.
    var nights = found.nights
    nights.merge(book.nights)
    nights.add(past)
    if nights != found.nights, !cloud.keep(nights) { return }
    (book.nights, isCloudBehind) = (nights, false)
    keep { $0.kept.nights = nights }
  }

  func keep(_ change: (inout Book) -> Void) {
    let before = book.kept
    change(&book)
    if book.kept != before { write() }
  }

  /// False when it isn't on disk. A file that couldn't be read is never written over.
  @discardableResult
  func write() -> Bool {
    guard isRead, let file else { return false }
    return file.write(book.kept) == .saved
  }
}
