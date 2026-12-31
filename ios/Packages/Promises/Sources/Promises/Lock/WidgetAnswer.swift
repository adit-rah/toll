import Foundation

/// What the lock leaves where its widget can read it, since a widget can't ask. The lock removes it
/// before every change and writes it again after, so that a phone with no room to write leaves no
/// answer rather than an old one. Whoever finds none says less: nothing about what's locked or when.
/// So does whoever finds one in a form it doesn't know, from after now (the clock was set back), past
/// `trueUntil`, or from another time zone.
public struct WidgetAnswer: Codable, Sendable, Equatable {
  /// The form it's written in. It goes up when a reader of the last one would get it wrong, also when a
  /// field of `LockStatus` comes to mean something else: no test sees that.
  public static let form = 1
  /// Where it is in the folder the app and its extensions share. It can be read before the phone is
  /// first unlocked, and stays out of backups.
  public static let name = "widget-answer.json"
  public static let file = "kept/" + name
  /// Stands for every friend, so that the file names none.
  public static let someFriend = UUID(
    uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))

  public let form: Int
  public let status: LockStatus
  /// When it was written.
  public let from: Date
  /// Until when `status` stays true without anyone touching anything: the next moment anything in it
  /// could change by itself, which may be seconds away.
  public let trueUntil: Date
  /// The identifier of the time zone it was written in.
  public let zone: String
  /// The hours of the last night that locked, as written down once it was over. They say nothing of
  /// what's locked now: `status` alone does. Nil when none is written, also by a form before it.
  public var lastNight: Span?

  /// Takes out what the file mustn't hold: names someone typed, why they paused, and who they're
  /// turning in with. That someone is away may be said, as the state and nothing more: no place, no
  /// distance and not since when.
  public init(_ status: LockStatus, from: Date, trueUntil: Date, zone: String) {
    form = Self.form
    self.status = status.withoutWhatIsPrivate
    self.from = from
    self.trueUntil = trueUntil
    self.zone = zone
  }
}

extension LockStatus {
  fileprivate var withoutWhatIsPrivate: LockStatus {
    let state: LockState =
      if case .paused(_, let until) = state { .paused(.chosen, until: until) } else { state }
    let tonight: Changed? =
      if case .turnIn = tonight { .turnIn(with: WidgetAnswer.someFriend) } else { tonight }
    let waiting: Waiting? =
      if case .pause(_, let until) = waiting { .pause(.chosen, until: until) } else { waiting }
    return LockStatus(
      state, span: span, apps: apps, unlocksLeft: unlocksLeft, version: version, tonight: tonight,
      daytime: daytime.map { DaytimeOn(id: $0.id, name: "", until: $0.until) },
      waiting: waiting, hasNoTimerToLock: hasNoTimerToLock)
  }
}
