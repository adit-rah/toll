import Foundation
import Promises

/// A notification to hand to iPhone at a time.
public struct Planned: Sendable, Equatable {
  public let message: ApprovedMessage
  public let at: Date
  public let sound: Bool
  /// Adds it to the list without lighting the screen.
  public let passive: Bool
  public let slot: Recipe.Slot
  let asks: Bool

  /// Every one this package creates starts with this, so it never removes another's.
  public static let prefix = "message."
  /// The extra button held notifications carry. None on what can't be sent less.
  public var fewer: Message.Button? {
    guard Messenger.takesFewer(message.message.topics) else { return nil }
    return .init(Phrase(Words.sendFewer), .answer(message: message.message.id, .fewer))
  }

  public var identifier: String {
    "\(Self.prefix)\(message.message.id).\(Int(at.timeIntervalSince1970))"
  }
}

extension Messenger {
  /// Every notification that should be waiting, from now to a week ahead. Planning again after any
  /// change replaces the lot, so what no longer passes is cancelled.
  public func notifications(for snapshot: Snapshot, appIsOpen: Bool = false) -> [Planned] {
    let calendar = snapshot.calendar
    let now = snapshot.now
    let broken =
      if case .broken = snapshot.lock.state { true } else { false }
    change {
      $0.settle(at: now, calendar: calendar)
      // What hasn't gone yet is decided again. A fault is told once until it's mended.
      $0.gifts.removeAll { $0.at.map { $0 <= now } == true }
      $0.sent.removeAll { $0.at > now && ($0.slot != .friend || $0.id.hasPrefix("gift.")) }
      if !broken { $0.faultTold = false }
    }
    settleCard(before: Context.date(of: now, calendar))
    var context = context(snapshot)
    let today = context.day
    var candidates: [(Int, Date, Recipe, ApprovedMessage)] = []
    for offset in -1..<Numbers.nightsAhead {
      context.day = today.adding(offset, in: calendar)
      for (order, recipe) in recipes.enumerated() where recipe.surfaces.contains(.notification) {
        guard let message = approved(recipe, context) else { continue }
        let at = message.message.shows.start
        if at >= now { candidates.append((order, at, recipe, message)) }
      }
    }
    // Faults first, so they get their moment; then in time order.
    candidates.sort {
      ($0.2.slot != .uncounted ? 1 : 0, $0.1, $0.0) < ($1.2.slot != .uncounted ? 1 : 0, $1.1, $1.0)
    }

    var history = history
    var planned: [Planned] = []
    for (_, at, recipe, message) in candidates {
      let isFault = recipe.id == "cannot-lock"
      if isFault && (history.faultTold || appIsOpen) { continue }
      if appIsOpen && recipe.id == "locked-late" { continue }
      if recipe.slot != .uncounted {
        if let quiet = history.quietUntil, at < quiet { continue }
        if !history.hasRoom(for: recipe.slot, id: recipe.id, at: at, calendar: calendar) {
          continue
        }
      }
      if !history.allows(recipe.id, everyDays: recipe.everyDays, at: at, calendar: calendar) {
        continue
      }
      // Two of the app's own are kept apart. A friend's note never costs one its place.
      let near = history.sent.contains {
        $0.slot != .friend && abs($0.at.timeIntervalSince(at)) < Numbers.apartMinutes * 60
      }
      if near || planned.contains(where: { $0.message.message.id == recipe.id && $0.at == at }) {
        continue
      }
      let at = history.clear(of: at, from: now)
      let night = context.isNight(at)
      planned.append(
        Planned(
          message: message, at: at, sound: isFault && !night, passive: night, slot: recipe.slot,
          asks: recipe.asks))
      history.sent.append(
        .init(
          id: recipe.id, at: at, slot: recipe.slot, asks: recipe.asks, answered: false,
          settled: false))
      if isFault { history.faultTold = true }
      // Half as often looks at when it was last shown. Kept only for this pass: a planned one that
      // is cancelled was never shown.
      history.kinds[recipe.id, default: .init()].lastShown = at
    }
    planGifts(context, &history, &planned)
    change {
      $0.sent = history.sent
      $0.faultTold = history.faultTold
      $0.gifts = history.gifts
    }
    return planned.sorted { $0.at < $1.at }
  }

  /// Gifts that are still waiting, each at the first daytime with room for it.
  private func planGifts(_ start: Context, _ history: inout History, _ planned: inout [Planned]) {
    var context = start
    let today = Context.date(of: context.now, context.calendar)
    for index in history.gifts.indices {
      let gift = history.gifts[index]
      context.event = .gave(gift.friend, window: gift.window)
      history.gifts[index].at = nil
      for offset in 0..<Numbers.nightsAhead {
        context.day = today.adding(offset, in: context.calendar)
        guard let message = approved(Recipe.gift, context) else { continue }
        let at = history.clear(of: message.message.shows.start, from: context.now)
        let id = message.message.id
        guard !context.isNight(at),
          history.hasRoom(for: .friend, id: id, at: at, calendar: context.calendar),
          history.allows(Recipe.gift.id, everyDays: nil, at: at, calendar: context.calendar)
        else { continue }
        history.kinds[Recipe.gift.id, default: .init()].lastShown = at
        planned.append(
          Planned(
            message: message, at: at, sound: false, passive: false, slot: .friend, asks: false))
        history.sent.append(
          .init(id: id, at: at, slot: .friend, asks: false, answered: false, settled: false))
        history.gifts[index].at = at
        break
      }
    }
  }

  /// A friend's note as a notification, when there may be one. Nil for one that shows nothing now.
  /// A gift is remembered until it has been shown.
  public func notification(for event: FriendEvent, _ snapshot: Snapshot) -> Planned? {
    if case .gave(let friend, let window) = event {
      change {
        if !$0.gifts.contains(where: { $0.friend.id == friend.id && $0.window == window }) {
          $0.gifts.append(.init(friend: friend, window: window))
        }
      }
    } else if !snapshot.situation.isDisjoint(with: [.newBaby, .hardTime]) {
      // It waits in the app for a day they open it, and the friend isn't told.
      return nil
    }
    let context = context(snapshot, event: event)
    for recipe in recipes where recipe.surfaces.contains(.friend) {
      guard let message = approved(recipe, context) else { continue }
      let at = message.message.shows.start
      // It still shows in the app.
      guard history.allows(recipe.id, everyDays: nil, at: at, calendar: context.calendar)
      else { return nil }
      let night = context.isNight(at)
      let sound = recipe.id == "go-to-bed" && context.history.friendSound && !night
      return Planned(
        message: message, at: at, sound: sound, passive: night, slot: .friend, asks: false)
    }
    return nil
  }

  /// A friend's note for the app to show when it's opened. Nil at night.
  public func note(for event: FriendEvent, _ snapshot: Snapshot) -> ApprovedMessage? {
    let context = context(snapshot, event: event)
    guard !context.isNight else { return nil }
    return recipes.lazy.filter { $0.surfaces.contains(.friend) }
      .compactMap { self.approved($0, context) }.first
  }
}
