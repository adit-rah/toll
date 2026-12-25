import Foundation
import Promises

/// iPhone's list of waiting notifications, as much of it as is needed.
public protocol NotificationCentre: Sendable {
  func isAllowed() async -> Bool
  func add(_ planned: Planned) async -> Bool
  func pending() async -> [String]
  func remove(_ identifiers: [String]) async
}

/// The only part that sends a notification. It counts them, and removes only what it made.
public actor Postbox: Outbox {
  private let messenger: Messenger
  private let centre: any NotificationCentre
  private var last: Snapshot?

  public init(_ messenger: Messenger, centre: any NotificationCentre) {
    self.messenger = messenger
    self.centre = centre
  }

  public func send(_ message: ApprovedMessage, at when: Date, sound: Bool) async -> Sent {
    guard let recipe = messenger.recipe(for: message.message.id),
      recipe.surfaces.contains(.notification) || recipe.surfaces.contains(.friend)
    else { return .notAllowed }
    // Whoever asks, nothing makes a sound after the lock.
    let night = isNight(when)
    return await send(
      Planned(
        message: message, at: when, sound: sound && !night,
        passive: night && recipe.slot == .friend, slot: recipe.slot, asks: recipe.asks))
  }

  /// A friend's note, as `notification(for:)` planned it.
  public func send(_ planned: Planned) async -> Sent {
    guard await centre.isAllowed() else { return .notAllowed }
    let history = messenger.history
    let slot = planned.slot
    if slot == .day || slot == .night, let quiet = history.quietUntil, planned.at < quiet {
      return .quietWeek
    }
    // Never two at the same moment.
    var at = planned.at
    while history.sent.contains(where: {
      abs($0.at.timeIntervalSince(at)) < Numbers.friendApartSeconds
    }) {
      at += Numbers.friendApartSeconds
    }
    let id = planned.message.message.id
    guard
      history.hasRoom(for: slot, id: id, at: at, calendar: last?.calendar ?? messenger.calendar())
    else {
      return .overTheLimit
    }
    let moved = Planned(
      // Moving it on may have carried it past the lock time.
      message: planned.message, at: at, sound: planned.sound && !isNight(at),
      passive: planned.passive || isNight(at),
      slot: slot, asks: planned.asks)
    guard await centre.add(moved) else { return .notAllowed }
    messenger.change {
      $0.sent.append(
        .init(id: id, at: at, slot: slot, asks: planned.asks, answered: false, settled: false))
    }
    return .planned
  }

  private func movedIntoNight(_ identifier: String, _ snapshot: Snapshot) -> Bool {
    guard !identifier.hasPrefix("\(Planned.prefix)go-to-bed."),
      let seconds = identifier.split(separator: ".").last.flatMap({ Double($0) })
    else { return false }
    let at = Date(timeIntervalSince1970: seconds)
    return at > snapshot.now && messenger.context(snapshot).isNight(at)
  }

  private func isNight(_ date: Date) -> Bool {
    if let last { return messenger.context(last).isNight(date) }
    let hour = messenger.calendar().component(.hour, from: date)
    return hour >= Numbers.nightFromHour || hour < Numbers.nightUntilHour
  }

  public func cancel(_ id: Message.ID) async {
    let mine = await centre.pending().filter { $0.hasPrefix("\(Planned.prefix)\(id).") }
    await centre.remove(mine)
    messenger.change { $0.sent.removeAll { $0.id == id && !$0.settled } }
  }

  /// Call after anything changes: a lock, a setting, a health answer.
  public func replan(_ snapshot: Snapshot, appIsOpen: Bool = false) async {
    last = snapshot
    let planned =
      await centre.isAllowed()
      ? messenger.notifications(for: snapshot, appIsOpen: appIsOpen) : []
    let wanted = Set(planned.map(\.identifier))
    let waiting = await centre.pending().filter { $0.hasPrefix(Planned.prefix) }
    // A friend's note that's waiting for the morning isn't part of the plan, so it stays.
    let friends = messenger.recipes.filter { $0.surfaces.contains(.friend) }.map {
      "\(Planned.prefix)\($0.id)."
    }
    let gone = waiting.filter { id in
      if wanted.contains(id) { return false }
      let fromFriend = friends.contains { id.hasPrefix($0) }
      return !fromFriend || !snapshot.situation.isDisjoint(with: .justTheLock)
        // Travel can move a waiting gift or invitation into the night.
        || movedIntoNight(id, snapshot)
    }
    await centre.remove(gone)
    for each in planned where !waiting.contains(each.identifier) { _ = await centre.add(each) }
  }
}
