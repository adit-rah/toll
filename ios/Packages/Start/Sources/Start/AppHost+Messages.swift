import Foundation
import Pages
import Promises

extension AppHost {
  /// Only a page asks for `snapshot`, so its question is in front of someone. It's the day's one.
  func saw(_ now: Snapshot) {
    sawLateNews(now)
    guard let asked = now.facts.value(FactKey<Message>("home.question"), at: now.now) else {
      return
    }
    let day = now.calendar.startOfDay(for: now.now)
    guard onPage?.id != asked.id || onPage?.day != day else { return }
    onPage = (asked.id, day)
    started.messages?.messages.shown(asked.id, at: now.now)
  }

  /// Everything iPhone is to show, decided again from how things stand. Nothing waits for it unless it
  /// asks to, and of two that are asked for close together the newer facts are the ones that stay.
  @discardableResult
  func replan(appIsOpen: Bool = true) -> Task<Void, Never>? {
    if appIsOpen, quiet != .zero {
      owesReplan = true
      whenQuiet()
      return nil
    }
    waiting?.work.cancel()
    waiting = nil
    return replan(snapshotForAll(), appIsOpen: appIsOpen)
  }

  /// Puts off what nobody is looking at until the taps stop, though never past a few seconds of them.
  func whenQuiet() {
    let since = waiting?.since ?? .now
    if waiting != nil, since.duration(to: .now) > quiet * 4 { return }
    waiting?.work.cancel()
    let work = Task { [weak self, quiet] in
      try? await Task.sleep(for: quiet)
      guard let self, !Task.isCancelled else { return }
      waiting = nil
      let now = recentLook()
      show(now)
      guard owesReplan else { return }
      owesReplan = false
      replan(now, appIsOpen: true)
    }
    waiting = (work, since)
  }

  @discardableResult
  private func replan(_ now: Snapshot, appIsOpen: Bool) -> Task<Void, Never>? {
    guard let outbox = started.messages?.outbox,
      started.reading.isDisjoint(with: [.lock, .plan, .messages])
    else { return nil }
    // A plan that can't be read now would read as none, and what's waiting would be taken back.
    guard now.planState != .unreadable, !keepers.contains(where: { $0.holdsBackMessages(now) })
    else { return nil }
    guard !isLockAhead else {
      waitsForLock = true
      return nil
    }
    started.messages?.messages.began(on: Self.firstNight(now))
    return Task { await outbox.replan(now, appIsOpen: appIsOpen) }
  }

  /// Before setup is over there's nothing to wake for. A lock never counts on being woken.
  func askForLater() {
    let now = ownLook()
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

  /// The app was woken and may show no page. Every part sees how things stand, as it would for one. It
  /// never refreshes, so whoever shows pages goes on hearing them.
  public func wake() async {
    take(await starter.start(at: clock(), in: calendar()))
    while let more = await starter.rest(at: clock(), in: calendar()) { take(more) }
    // First, so that a wake that's cut short still brings another.
    askForLater()
    defer { lastLook = nil }
    guard !started.reading.contains(.plan) else { return await starter.settled() }
    _ = snapshotForAll()
    for part in keepers { await part.settled() }
    await replan(appIsOpen: false)?.value
    await starter.settled()
  }

  /// The app left the screen. What was held back because someone was looking is planned after all.
  public func leave() async {
    doors.wasLocked = nil
    isAway = true
    (started.lock as? DooredLock)?.ahead?.isLeft()
    askForLater()
    await lockCatchesUp()
    await replan(appIsOpen: false)?.value
    await settled()
  }

  /// With nobody looking, what comes next goes by what the lock did and not by what it was asked.
  func lockCatchesUp() async { await (started.lock as? DooredLock)?.ahead?.settled() }

  /// All that was asked is done and on the disk: from here on iPhone may stop the app.
  public func settled() async {
    await starter.settled()
    for part in keepers { await part.settled() }
  }
}
