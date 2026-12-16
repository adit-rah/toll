import Foundation
import TollCore
import TollData

/// The heads-up before each night (D68, #104): the rule is `HeadsUp` in TollCore; this hands its
/// plan to iOS and asks iOS once.
extension AppModel {
  /// At launch, a background one for a region event included, and every foreground. A file from a
  /// build that had the heads-up on by default is settled against the answer first (D132).
  func readNotifications() async {
    let permission = await NotificationAdapter.permission()
    if permission != notifications { notifications = permission }
    if state.headsUp == nil, !readOnly { send(.permission, [.settleHeadsUp(permission)]) }
    syncHeadsUp()
  }

  /// Tonight's card and Settings' switch. iOS asks only the first time; after a denial Settings
  /// offers iOS Settings instead. From Tonight's offer, the band then says how it went, once
  /// (#160).
  func turnOnHeadsUp(fromOffer: Bool = false) async {
    send(.edit, [.headsUp(true)])
    if notifications == nil { notifications = await NotificationAdapter.permission() }
    if notifications == .notAsked { notifications = await NotificationAdapter.request() }
    if fromOffer { headsUpTurnedOn = true }
    syncHeadsUp()
  }

  func turnOffHeadsUp() {
    send(.edit, [.headsUp(false)])
  }

  /// Tonight's answer card's OK (#160). Refused by iOS, the heads-up can't come, so it's turned
  /// off here too and the card doesn't come back; Settings turns it on again (D133).
  func headsUpAnswerSeen() {
    headsUpTurnedOn = false
    if notifications == .denied, state.headsUp == true { turnOffHeadsUp() }
  }

  /// Hands iOS the plan when it differs from what it has. Unread permission waits: an empty plan
  /// then would clear notifications that are still right.
  func syncHeadsUp() {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    guard let notifications else { return }
    let plan = HeadsUp.schedule(
      state, screenTime: screenTime == .approved, permission: notifications, now: Date(),
      calendar: .current, config: config)
    // Dawn's reminder at bed goes with it (D123): handing iOS a plan replaces everything pending.
    let dawn = DawnReminder.schedule(
      state, oled: oled, permission: notifications, now: Date(), calendar: .current,
      config: config)
    // And the notices: nights off now using free nights (D146), Monthly unchecked (D163).
    let notices = LocalNotice.all(
      state, permission: notifications, now: Date(), calendar: .current, config: config)
    guard plan != scheduledHeadsUps || dawn != scheduledDawn || notices != scheduledNotices
    else { return }
    scheduledHeadsUps = plan
    scheduledDawn = dawn
    scheduledNotices = notices
    NotificationAdapter.schedule(plan, dawn: dawn, notices: notices)
  }
}
