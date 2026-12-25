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
      $0.sent.removeAll { $0.at > now && $0.slot != .friend }
      if !broken { $0.faultTold = false }
    }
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
      // Never two at once, a friend's included.
      let near = history.sent.contains {
        abs($0.at.timeIntervalSince(at)) < Numbers.apartMinutes * 60
      }
      if near || planned.contains(where: { $0.message.message.id == recipe.id && $0.at == at }) {
        continue
      }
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
      if recipe.everyDays != nil { history.kinds[recipe.id, default: .init()].lastShown = at }
    }
    change {
      $0.sent = history.sent
      $0.faultTold = history.faultTold
    }
    return planned.sorted { $0.at < $1.at }
  }

  /// A friend's note, when it may be shown. Nil for one that shows nothing.
  public func notification(for event: FriendEvent, _ snapshot: Snapshot) -> Planned? {
    let context = context(snapshot, event: event)
    for recipe in recipes where recipe.surfaces.contains(.friend) {
      guard let message = approved(recipe, context) else { continue }
      let at = message.message.shows.start
      let night = context.isNight(at)
      let sound = recipe.id == "go-to-bed" && context.history.friendSound && !night
      return Planned(
        message: message, at: at, sound: sound, passive: night, slot: .friend, asks: false)
    }
    return nil
  }
}
