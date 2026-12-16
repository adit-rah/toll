import Foundation

/// Setup's first two screens (D165): Dusk, with one button, then the deal for whoever must see
/// it, then setup's steps. Apple asks that the free nights' length, what stops when they end and
/// what must be paid be stated before they start, so everyone who hasn't paid and has no free
/// nights running sees the deal; whoever has them running, or has paid, goes straight on.
public struct SetupEntry: Equatable, Sendable {
  /// What the deal says about the free nights.
  public enum Deal: Hashable, Sendable {
    /// None on record for this phone or Apple ID: they start at Done.
    case fresh
    /// Used on this phone or Apple ID. Before setup only its hours so far are known, not the
    /// hours they were used on or the nights turned off (D141), so when they ended can't be said
    /// for sure: the deal says only that they're used. Counted on those hours, they may read as
    /// used a little early, never late, so nobody is promised nights they don't have.
    case used
  }

  public enum Next: Equatable, Sendable {
    case deal(Deal)
    /// Setup's screens to open, the last one shown, so Back works as it did: the step kept
    /// progress was left on, or Fit Dusk to your sleep.
    case steps([SetupDraft.Step])
  }

  /// Someone coming back: Dusk's button reads Continue rather than Get started.
  public var returning: Bool
  public var next: Next

  /// - `kept`: the screens kept progress reopens (`SetupDraft.path`), empty when none was kept.
  /// - `start`: the free nights' start as both Keychain copies read now. An unreadable copy counts
  ///   as a start no later than it was written, so it never offers new free nights (#140). With a
  ///   copy unknown, the other decides; with both unknown, nothing is on record for the words, and
  ///   Done writes nothing over them (`TrialStart.begun`).
  /// - `trial`: what Dusk keeps, including a start already settled into it and what StoreKit last
  ///   said. Before StoreKit answers on a new install, nothing is bought or subscribed, so the deal
  ///   shows, with Restore; a copy kept from before still counts, as everywhere (D163).
  /// - `sleep`: the hours setup has so far, which decide when free nights on record end.
  public init(
    kept: [SetupDraft.Step], start: TrialStart, trial: TrialState, now: Date,
    sleep: WeeklySchedule, calendar: Calendar, config: TollConfig
  ) {
    let started = [start.start, trial.start].compactMap { $0 }.min()
    let paid = trial.paid(at: now, config: config)
    returning =
      !kept.isEmpty || started != nil || paid || trial.purchased || trial.subscription != nil
    if !kept.isEmpty {
      // Kept progress was made past the deal, or past Dusk while nothing had to be said.
      next = .steps(kept)
    } else if paid {
      next = .steps([.fit])
    } else if trial.ended != nil {
      next = .deal(.used)
    } else if let started {
      let end = Trial.lastEnd(since: started, sleep: sleep, calendar: calendar, config: config)
      if let end, end <= now {
        next = .deal(.used)
      } else {
        next = .steps([.fit])
      }
    } else {
      next = .deal(.fresh)
    }
  }

  public var button: String { returning ? Copy.Setup.continue : Copy.Setup.getStarted }
}
