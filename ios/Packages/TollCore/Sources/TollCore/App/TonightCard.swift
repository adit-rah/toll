import Foundation

/// A card in Tonight's band (#102): an offer, or a card about the night. `TonightBand` decides
/// when each shows and which wins; a new kind adds its case here, its facts to `bandFacts`, and its
/// kind to `TonightCard.kind`.
public enum TonightCard: String, Codable, Hashable, Sendable, CaseIterable {
  /// "Only when I'm home?": from the morning after the first night, while home isn't set (D68).
  case home
  /// "A heads-up before your night?": from the morning after the first night, until the person
  /// answers it here or in Settings (D68, #104, D132). Home goes first: one offer at a time.
  case headsUp
  /// Monday's card (D76): this week's gap, and last week's to keep. From the judgement at noon until
  /// Tuesday's noon, unless answered. It goes before the offers: it's about tonight. With a week's
  /// start held too, it says the whole lock and answers both (D135).
  case gapWeek
  /// Personal timing's week (D135): a start away from the person's own, with its time, its nights
  /// and why, from the draw until noon after its first night, unless answered. A new start away
  /// from their own shows it again.
  case timingWeek
  /// "Lock apps 15 min before bed?": once, for an install from before D76.
  case gapOffer
  /// "Something for the next 15 minutes?": once, in the gap before bed, introducing the "Before
  /// bed" capsule (D80). After warnings, home and the heads-up.
  case beforeBed
  /// "Wake to light?" (D123): Dawn, after home, the heads-up and the gap offer, on a phone whose
  /// black is dark, while Dawn is off.
  case dawn
}

extension DuskState {
  /// Whether the Sleep block waits for home, as the user last chose it: a held edit counts (B-3), so
  /// the offer goes as soon as it's answered.
  public var homeIsSet: Bool {
    guard let sleep = sleepBlock else { return false }
    if case .save(let draft) = pending[sleep.id] { return draft.place != nil }
    return sleep.place != nil
  }

  /// When a change to "Only when I'm home" made during the night takes effect (B-3): the night's
  /// end, while the held edit changes the place. Nil when nothing waits.
  public var homeChangeAt: Date? {
    guard let sleep = sleepBlock, case .save(let draft) = pending[sleep.id],
      draft.place != sleep.place
    else { return nil }
    return runtime.active[sleep.id]
  }

  public func dismissed(_ card: TonightCard) -> Bool {
    dismissedCards.contains(card.rawValue)
  }
}

extension HomeSnapshot {
  /// Each card's own facts, for `TonightBand`, which decides when each kind may show and which
  /// wins. Offers need a night to have ended since setup: the user has had one, and the offer has a
  /// reason.
  static func bandFacts(
    _ state: DuskState, now: Date, calendar: Calendar, notifications: NotificationPermission,
    untilBed: Int?, headsUpTurnedOn: Bool = false, dawn: DawnContext? = nil
  ) -> TonightBand.Facts {
    var facts = TonightBand.Facts()
    facts.dawnAnswer = dawn?.turnedOn == true && state.dawn.on
    // Only once iOS has answered: while its prompt is up, the offer stays as it was.
    if headsUpTurnedOn, state.headsUp == true, notifications != .notAsked {
      facts.headsUpAnswer = notifications
    }
    // Also after the offer's own refusal is put away: the heads-up is still on and can't come.
    facts.headsUpRefused = state.headsUp == true && notifications == .denied
    // Turned off (D141), nothing is offered: it waits for Dusk to be on.
    facts.entitled = (state.trial.entitled || state.isBlocking) && state.off(at: now) == nil
    facts.blocking = state.isBlocking
    facts.nextLock = state.lockSleep?.schedule.nextStart(after: now, calendar: calendar)
    facts.beforeBed = untilBed != nil && !state.dismissed(.beforeBed)
    if let finished = state.setupFinishedAt, let sleep = state.sleepBlock {
      facts.nightEnded =
        sleep.schedule.lastEnd(atOrBefore: now, calendar: calendar).map { $0 > finished } == true
    }
    // Either buffer's change, before sleep first (#144).
    if let side = GapRules.changed(state), state[side].change?.week == nightKey(now, calendar) {
      facts.gapWeek = true
    }
    facts.timingWeek = WeekLock.timingWeekDue(state, now: now, calendar: calendar)
    // The offer stays while iOS's prompt is up, though Turn on already put it away.
    facts.setup =
      headsUpTurnedOn && notifications == .notAsked
      ? .headsUp : setupOffer(state, oled: dawn?.oled == true)
    return facts
  }

  /// Home, then the heads-up, then the gap offer, then Dawn: one offer at a time (D72, D123). The
  /// heads-up's waits for the person's answer, whatever iOS has said (D132).
  static func setupOffer(_ state: DuskState, oled: Bool = false) -> TonightCard? {
    if !state.homeIsSet, !state.dismissed(.home) { return .home }
    if state.headsUp == false, !state.dismissed(.headsUp) { return .headsUp }
    if state.gap.offered, state.gap.minutes == 0 { return .gapOffer }
    if oled, !state.dawn.on, !state.dismissed(.dawn) { return .dawn }
    return nil
  }
}
