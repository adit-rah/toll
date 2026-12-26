import Foundation
import Promises

extension AppHost {
  /// Everything iPhone is to show, decided again from how things stand. Nothing waits for it unless it
  /// asks to, and of two that are asked for close together the newer facts are the ones that stay.
  @discardableResult
  func replan(appIsOpen: Bool = true) -> Task<Void, Never>? {
    guard let outbox = started.messages?.outbox,
      started.reading.isDisjoint(with: [.lock, .plan, .messages])
    else { return nil }
    let now = snapshot()
    // A plan that can't be read now would read as none, and what's waiting would be taken back.
    guard now.planState != .unreadable, !keepers.contains(where: { $0.holdsBackMessages(now) })
    else { return nil }
    started.messages?.messages.began(on: Self.firstNight(now))
    return Task { await outbox.replan(now, appIsOpen: appIsOpen) }
  }

  /// Before setup is over there's nothing to wake for. A lock never counts on being woken.
  func askForLater() {
    let now = snapshot()
    if !keepers.contains(where: { $0.holdsBackMessages(now) }) { later() }
  }

  /// The first night anything is saved of, or tonight for someone who has just finished setting up.
  private static func firstNight(_ now: Snapshot) -> Night {
    let locked = now.past.first { $0.record != nil }?.night
    let planned = now.planHistory.compactMap { event in
      if case .started = event.what { Night(containing: event.at, in: now.calendar) } else { nil }
    }
    let saved = now.nights.map(\.night) + planned + (locked.map { [$0] } ?? [])
    return saved.min() ?? Night(containing: now.now, in: now.calendar)
  }

  /// The app left the screen. What was held back because someone was looking is planned after all.
  public func leave() async {
    askForLater()
    await replan(appIsOpen: false)?.value
  }
}
