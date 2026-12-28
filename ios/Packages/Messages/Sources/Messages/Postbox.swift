import Foundation
import Promises

/// iPhone's list of waiting notifications, as much of it as is needed.
public protocol NotificationCentre: Sendable {
  func isAllowed() async -> Bool
  func add(_ planned: Planned) async -> Bool
  func pending() async -> [String]
  func remove(_ identifiers: [String]) async
  /// Those already shown that are still listed.
  func delivered() async -> [String]
  func removeDelivered(_ identifiers: [String]) async
}

/// The only part that sends a notification. It counts them, and removes only what it made.
public actor Postbox: Outbox {
  private let messenger: Messenger
  private let centre: any NotificationCentre
  private var last: Snapshot?
  private var newest: (snapshot: Snapshot, appIsOpen: Bool)?
  private var planning: Task<Void, Never>?

  public init(_ messenger: Messenger, centre: any NotificationCentre) {
    self.messenger = messenger
    self.centre = centre
  }

  public func send(_ message: ApprovedMessage, at when: Date, sound: Bool) async -> Sent {
    guard let recipe = messenger.recipe(for: message.message.id),
      recipe.surfaces.contains(.notification) || recipe.surfaces.contains(.friend),
      !messenger.history.hasSwitchedOff(recipe)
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
    // It may have been planned before a switch went off.
    if isSwitchedOff(planned.message.message.id, history) { return .notAllowed }
    let slot = planned.slot
    if slot == .day || slot == .night, let quiet = history.quietUntil, planned.at < quiet {
      return .quietWeek
    }
    // Never two at the same moment.
    let at = history.clear(of: planned.at, from: planned.at)
    let id = planned.message.message.id
    guard
      history.hasRoom(for: slot, id: id, at: at, calendar: last?.calendar ?? messenger.calendar())
    else {
      return .overTheLimit
    }
    // Nothing sold or asked goes out at night. A gift stays remembered for the day.
    if at != planned.at, isNight(at),
      !planned.message.message.topics.isDisjoint(with: Messenger.neverAtNight)
    {
      return .notAllowed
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
      if let gift = $0.gifts.firstIndex(where: {
        "gift.\($0.friend.id.uuidString)" == id && $0.at == nil
      }) {
        $0.gifts[gift].at = at
      }
    }
    return .planned
  }

  private func isSwitchedOff(_ id: Message.ID, _ history: History) -> Bool {
    messenger.recipe(for: id).map(history.hasSwitchedOff) ?? false
  }

  /// "In 10 minutes" stops being true at the lock, so it's taken off the list.
  private func expire(at now: Date) async {
    let prefix = "\(Planned.prefix)\(Recipe.lockReminder.id)."
    let over = Double(Numbers.reminderBeforeLockMinutes) * 60
    let stale = await centre.delivered().filter { id in
      guard id.hasPrefix(prefix), let at = Self.time(of: id) else { return false }
      return at.addingTimeInterval(over) <= now
    }
    await centre.removeDelivered(stale)
  }

  /// Read from the identifier, which ends in it.
  private static func time(of identifier: String) -> Date? {
    identifier.split(separator: ".").last.flatMap { Double($0) }.map {
      Date(timeIntervalSince1970: $0)
    }
  }

  private func movedIntoNight(_ identifier: String, _ snapshot: Snapshot) -> Bool {
    guard !identifier.hasPrefix("\(Planned.prefix)go-to-bed."),
      let at = Self.time(of: identifier)
    else { return false }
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
    newest = (snapshot, appIsOpen)
    // One at a time: two interleaved could each put back what the other took away.
    let task =
      planning
      ?? Task {
        while let next = newest {
          newest = nil
          await plan(next.snapshot, appIsOpen: next.appIsOpen)
        }
        planning = nil
      }
    planning = task
    await task.value
  }

  private func plan(_ snapshot: Snapshot, appIsOpen: Bool) async {
    last = snapshot
    let planned =
      await centre.isAllowed()
      ? messenger.notifications(for: snapshot, appIsOpen: appIsOpen) : []
    let wanted = Set(planned.map(\.identifier))
    let waiting = await centre.pending().filter { $0.hasPrefix(Planned.prefix) }
    // A friend's note that's waiting for the morning isn't part of the plan, so it stays.
    // Gifts are part of the plan.
    let friends = messenger.recipes.filter {
      $0.surfaces.contains(.friend) && $0.id != Recipe.gift.id
    }.map { "\(Planned.prefix)\($0.id)." }
    let gone = waiting.filter { id in
      if wanted.contains(id) { return false }
      // Switched off, it goes even when it's due.
      if isSwitchedOff(String(id.dropFirst(Planned.prefix.count)), messenger.history) {
        return true
      }
      // One whose time has come is going out, and taking it back now could lose it.
      if let at = Self.time(of: id), at <= snapshot.now { return false }
      let fromFriend = friends.contains { id.hasPrefix($0) }
      // Travel can move a waiting gift or invitation into the night.
      return !fromFriend || movedIntoNight(id, snapshot)
    }
    await centre.remove(gone)
    await expire(at: snapshot.now)
    for each in planned where !waiting.contains(each.identifier) { _ = await centre.add(each) }
  }
}
