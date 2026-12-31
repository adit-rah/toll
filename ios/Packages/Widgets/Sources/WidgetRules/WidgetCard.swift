import Foundation
import Promises

/// One widget at one moment: what it says, its button and what its picture needs. It's all the
/// widget draws from, so it's all that has to be true.
public struct WidgetCard: Sendable, Equatable {
  /// The small line. Nil when the widget says nothing.
  public var lead: String?
  /// The large line under it: a time, a length of sleep or a day. Nil when there's none.
  public var big: String?
  /// A second sentence, where there is one.
  public var note: String?
  /// What VoiceOver reads.
  public var voice: String
  public var padlock: Bool
  /// Two at most, the main one first.
  public var buttons: [Button]
  /// Where a tap anywhere else goes.
  public var opens: PageID
  /// For someone awake at night: darker still.
  public var dimmed: Bool
  /// It says something of their sleep or health, which iPhone hides where it hides private things.
  public var isPrivate: Bool
  /// The lock's own next span, or the one that's on: what the card's words go by.
  public var span: Span?
  /// The night the picture is drawn for, whose lock the light comes down to, or whose unlock it has
  /// just risen from. Only for drawing. Nil when there's none to show: nothing may be said of a lock,
  /// or nothing will lock.
  public var sky: Span?
  /// Only for the round one on the Lock Screen.
  public var circle: CircleFace?

  public struct Button: Sendable, Equatable {
    public var label: String
    public var tap: WidgetTap
    /// The filled look. Otherwise it's outlined.
    public var filled: Bool

    public init(_ label: String, _ tap: WidgetTap, filled: Bool = true) {
      self.label = label
      self.tap = tap
      self.filled = filled
    }
  }

  public init(
    lead: String? = nil, big: String? = nil, note: String? = nil, voice: String = "",
    padlock: Bool = false, buttons: [Button] = [], opens: PageID = .tonight, dimmed: Bool = false,
    span: Span? = nil, circle: CircleFace? = nil, isPrivate: Bool = false, sky: Span? = nil
  ) {
    self.lead = lead
    self.big = big
    self.note = note
    self.voice = voice
    self.padlock = padlock
    self.buttons = buttons
    self.opens = opens
    self.dimmed = dimmed
    self.isPrivate = isPrivate
    self.span = span
    self.sky = sky
    self.circle = circle
  }
}
