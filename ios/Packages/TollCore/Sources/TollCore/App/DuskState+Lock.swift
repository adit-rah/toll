import Foundation

/// What the features beside the lock decide of it, and when they run in its reconcile.
extension DuskState: LockHost {
  /// Nothing locks once the free nights are over unbought, but a lock begun in them runs to its end
  /// (D141). An end not known is the distant past: a refund lifts at once.
  public var closedSince: Date? {
    trial.entitled ? nil : trial.accessEnded ?? .distantPast
  }

  public var margins: NightMargins { NightMargins(before: lead, after: after.minutes) }

  public func margins(forNight night: Date) -> NightMargins {
    NightMargins.by(gap, after, timing)(night)
  }

  public mutating func apply(
    _ command: Command, now: Date, calendar: Calendar, config: TollConfig
  ) -> CommandError? {
    Engine.apply(command, to: &self, now: now, calendar: calendar, config: config)
  }

  public mutating func willNoteEnds(_ moment: LockMoment, config: TollConfig) {
    HeadsUp.note(&self, now: moment.now)
    Trial.advance(
      &self, now: moment.endsBy, boot: moment.boot, calendar: moment.calendar, config: config)
    SkipRules.mark(&self, now: moment.endsBy, calendar: moment.calendar, config: config)
  }

  public mutating func didNoteEnds(_ moment: LockMoment, config: TollConfig) {
    GapRules.advance(&self, now: moment.now, calendar: moment.calendar, config: config)
  }

  public mutating func changeHours(
    _ moment: LockMoment, active: [BlockID: Date], config: TollConfig
  ) -> Bool {
    let buffers = GapRules.applyHeld(
      &self, active: active, now: moment.now, calendar: moment.calendar)
    let timed = TimingRules.advance(
      &self, now: moment.now, calendar: moment.calendar, config: config)
    return buffers || timed
  }

  public mutating func didDecide(_ moment: LockMoment) {
    GapRules.tally(&self, now: moment.now, calendar: moment.calendar)
  }

  public mutating func nightPauseOpened(askedAt: Date, calendar: Calendar) {
    GapRules.pauseOpened(&self, askedAt: askedAt, calendar: calendar)
  }

  public mutating func didReconcile(_ moment: LockMoment, config: TollConfig) {
    HeadsUp.mark(&self, now: moment.now, calendar: moment.calendar, config: config)
  }
}

extension TollConfig: LockConfigured {}
