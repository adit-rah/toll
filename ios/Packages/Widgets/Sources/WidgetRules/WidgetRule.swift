import Foundation
import Promises

/// The one rule for what a widget shows. The words are the messages', so the widget and the app say
/// the same thing. This decides which of them may stand on a Home Screen, and what goes with it.
public enum WidgetRule {
  /// What holds without the lock's answer: the plan's times. Nothing about
  /// what's locked, when it locks or whether it can.
  static let holdsAnyway: Set<String> = ["free-time", "dim-lights", "go-outside", "last-coffee"]
  /// The one question a widget asks.
  static let asks = "offer-late-event"

  /// With no plan's day, or one that's run out, it's the window alone.
  public static func card(
    at now: Date, in calendar: Calendar, _ inputs: WidgetInputs, _ messages: any MessagePart,
    size: WidgetSize = .wide
  ) -> WidgetCard {
    let known = inputs.status(at: now, in: calendar)
    let circle = size == .lockCircle ? CircleFace.of(known, at: now, in: calendar) : nil
    if known == nil, inputs.day(at: now, in: calendar) == nil { return WidgetCard(circle: circle) }
    let snapshot = inputs.snapshot(at: now, in: calendar)
    var said = messages.message(for: snapshot)?.message
    if known != nil, size.takesButtons, let question = messages.question(for: snapshot)?.message,
      // It needs the name above it, which only home draws.
      question.id != "ask-stillIll",
      question.id == asks, question.rank < said?.rank ?? .lockTime
    {
      said = question
    }
    if known == nil, let id = said?.id, !holdsAnyway.contains(id) { said = nil }
    var card = WidgetCard(span: known?.span, circle: circle)
    guard let said else { return card }
    let lines = TitleLines.split(said.title.text)
    card.lead = lines.lead
    card.big = lines.big
    card.note = said.detail?.text
    card.voice = [said.title.voice, said.detail?.voice].compactMap { $0 }.joined(separator: " ")
    card.opens = said.opens
    card.dimmed = said.id == "cant-sleep"
    if case .locked = known?.outlook, said.rank == .locked, said.id != "cant-sleep" {
      card.padlock = true
    }
    if let known, size.takesButtons { card.buttons = buttons(said, night: known.isNight) }
    return card
  }

  /// The message's buttons that a widget may have. Once the night has begun there's only taking
  /// back a tap made a moment ago: nothing is asked in the dark.
  private static func buttons(_ message: Message, night: Bool) -> [WidgetCard.Button] {
    let allowed = message.buttons.compactMap { button -> WidgetCard.Button? in
      guard let tap = WidgetTap(button.command), !night || tap == .undo else { return nil }
      return .init(button.label.text, tap)
    }
    return Array(allowed.prefix(2))
  }
}
