import Foundation

/// What the lock leaves where its widget can read it, since a widget can't ask. The lock removes it
/// before every change and writes it again after, so that a phone with no room to write leaves no
/// answer rather than an old one. Whoever finds none, or one in a form it doesn't know, or one past
/// `trueUntil`, says less: nothing about what's locked or when.
public struct WidgetAnswer: Codable, Sendable, Equatable {
  /// The form it's written in. It goes up when a reader of the last one would get it wrong.
  public static let form = 1
  /// Its name in the folder the app and its extensions share.
  public static let file = "widget-answer.json"

  public let form: Int
  public let status: LockStatus
  /// Until when `status` stays true without anyone touching anything: the next moment a lock, an
  /// unlock or a pause would start or end by itself.
  public let trueUntil: Date

  public init(_ status: LockStatus, trueUntil: Date) {
    form = Self.form
    self.status = status
    self.trueUntil = trueUntil
  }
}
