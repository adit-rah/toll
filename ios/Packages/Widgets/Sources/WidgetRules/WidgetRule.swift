import Foundation
import Promises
import Words

/// The one rule for what a widget shows. The words are the messages', so the widget and the app say
/// the same thing. This decides which of them may stand on a Home Screen, and what goes with it.
public enum WidgetRule {
  /// What holds without the lock's answer: the plan's times. Nothing about
  /// what's locked, when it locks or whether it can.
  static let holdsAnyway: Set<String> = ["free-time", "dim-lights", "go-outside", "last-coffee"]
  /// The questions a widget asks. How they slept is for the large one alone.
  static let asksOffer = "offer-late-event"
  static let asksSleep = "how-slept"
  private static let warnings: Set<String> = ["short-night", "sleepy-by-day"]
  private static let health: Set<Message.Topic> = [.sleepLength, .sleepTimes, .health, .test]

  /// With no plan's day, or one that's run out, it's the window alone.
  public static func card(
    at now: Date, in calendar: Calendar, _ inputs: WidgetInputs, _ messages: any MessagePart,
    size: WidgetSize = .wide
  ) -> WidgetCard {
    let known = inputs.status(at: now, in: calendar)
    let circle = size == .lockCircle ? CircleFace.of(known, at: now, in: calendar) : nil
    if let span = inputs.hoursBridged(at: now, in: calendar) {
      let hours = Format.range(time(span.lock, calendar), time(span.unlock, calendar))
      return WidgetCard(lead: hours, voice: hours, circle: circle)
    }
    if known == nil, inputs.day(at: now, in: calendar) == nil { return WidgetCard(circle: circle) }
    let snapshot = inputs.snapshot(at: now, in: calendar, size: size)
    var said = messages.message(for: snapshot)?.message
    var warning: Message?
    if known != nil, size.takesButtons, let question = messages.question(for: snapshot)?.message,
      // It needs the name above it, which only home draws.
      question.id != "ask-stillIll",
      asks(question, over: said, size: size)
    {
      // The question is asked only after a night that warns about driving, and it never costs the
      // warning its place.
      if question.id == asksSleep { warning = said.flatMap { warnings.contains($0.id) ? $0 : nil } }
      said = question
    }
    if known == nil, let id = said?.id, !holdsAnyway.contains(id) { said = nil }
    let sky = WidgetSky.night(known, inputs, at: now, in: calendar)
    var card = WidgetCard(span: known?.span, circle: circle, sky: sky)
    guard let said else { return card }
    // A test's day is one sentence, set whole.
    let lines: (lead: String, big: String?) =
      said.id == "test-today" ? (said.title.text, nil) : TitleLines.split(said.title.text)
    card.lead = lines.lead
    card.big = lines.big
    // A long word can't be broken, and the small one has no width for it set large. So a day's name,
    // or "midnight", stays in its sentence, which breaks over lines.
    if size == .small, let word = card.big, word.first?.isNumber != true {
      (card.lead, card.big) = (lines.lead + " " + word, nil)
    }
    // A test's day has no count: it runs until its answer is clear.
    card.note = warning?.title.text ?? (said.id == "test-today" ? nil : said.detail?.text)
    card.isPrivate = said.id == asksSleep || !said.topics.isDisjoint(with: health)
    card.voice = [
      said.title.voice, card.note.flatMap { _ in (warning?.title ?? said.detail)?.voice },
    ].compactMap { $0 }.joined(separator: " ")
    card.opens = said.opens
    card.dimmed = said.id == "cant-sleep"
    if case .locked = known?.outlook, said.rank == .locked, said.id != "cant-sleep" {
      card.padlock = true
    }
    if let known, size.takesButtons { card.buttons = buttons(said, night: known.isNight) }
    return card
  }

  private static func time(_ date: Date, _ calendar: Calendar) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }

  private static func asks(_ question: Message, over said: Message?, size: WidgetSize) -> Bool {
    switch question.id {
    case asksOffer: question.rank < said?.rank ?? .lockTime
    // It stands over the morning's own lines, and never over what the lock has to say.
    case asksSleep:
      size.asksForMore && said.map { $0.rank >= .waking || warnings.contains($0.id) } ?? true
    default: false
    }
  }

  /// The message's buttons that a widget may have. Once the night has begun there's only taking
  /// back a tap made a moment ago: nothing is asked in the dark.
  private static func buttons(_ message: Message, night: Bool) -> [WidgetCard.Button] {
    let allowed = message.buttons.compactMap { button -> WidgetCard.Button? in
      var tap = WidgetTap(button.command)
      // Both answers are written down, and only the second goes on to a page.
      if message.id == asksSleep { tap = tap == .sleptWell ? .sleptWell : .sleptBadly }
      guard let tap, !night || tap == .undo else { return nil }
      return .init(button.label.text, tap)
    }
    return allowed.prefix(2).enumerated().map { index, button in
      var button = button
      button.filled = index == 0 && message.id != asksSleep && !button.tap.leavesOff
      return button
    }
  }
}
