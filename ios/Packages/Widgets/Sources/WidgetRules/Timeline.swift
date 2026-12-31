import Foundation
import Promises

/// The widget can't know the present: it's drawn ahead. So the cards are made for the moments to
/// come, only as far as the lock's answer holds, and the last one says nothing that needs it.
public struct WidgetTimeline: Sendable, Equatable {
  public struct Entry: Sendable, Equatable {
    public var at: Date
    public var card: WidgetCard
  }

  /// In order. The first is now. iPhone keeps showing the last one until it asks again.
  public var entries: [Entry]
  /// When to ask iPhone to have the widget made again.
  public var again: Date

  public static func make(
    from now: Date, in calendar: Calendar, _ inputs: WidgetInputs, _ messages: any MessagePart,
    size: WidgetSize = .wide
  ) -> WidgetTimeline {
    let known = inputs.status(at: now, in: calendar)
    let until = known.flatMap { _ in inputs.answer?.trueUntil } ?? .distantFuture
    let end = min(until, now.addingTimeInterval(Numbers.ahead))
    var entries: [Entry] = []
    for at in moments(from: now, to: end, in: calendar, inputs, known) {
      let card = WidgetRule.card(at: at, in: calendar, inputs, messages, size: size)
      if let last = entries.last, last.card == card, !lightMoved(last.at, at, card.sky),
        !(size.hasPicture && at.timeIntervalSince(last.at) >= Numbers.pictureStep)
      {
        continue
      }
      entries.append(Entry(at: at, card: card))
    }
    // From `end` on the answer isn't believed, so this one says less by itself.
    // An answer that runs out on the way says nothing of itself, but its hours are still bridged.
    var quiet = inputs
    if end < until { quiet.answer = nil }
    let last = WidgetRule.card(at: end, in: calendar, quiet, messages, size: size)
    entries.append(Entry(at: end, card: last))
    if let span = quiet.hoursBridged(at: end, in: calendar) {
      let over = span.lock.addingTimeInterval(Numbers.bridge)
      let card = WidgetRule.card(at: over, in: calendar, quiet, messages, size: size)
      entries.append(Entry(at: over, card: card))
    }
    return WidgetTimeline(entries: entries, again: end)
  }

  /// Whether the light has moved far enough to be seen: on its way down to the lock, and part of the
  /// way up after the unlock, which would otherwise show no light until the next picture.
  private static func lightMoved(_ last: Date, _ at: Date, _ span: Span?) -> Bool {
    guard let span else { return false }
    let rising = [Numbers.lightPartWayUp, Numbers.lightUp].map(span.unlock.addingTimeInterval)
    if rising.contains(where: { last < $0 && $0 <= at }) { return true }
    guard at < span.lock, span.lock.timeIntervalSince(at) < Numbers.lightComesDown
    else { return false }
    return at.timeIntervalSince(last) >= Numbers.lightStep
  }

  /// Now, every few minutes after it, and each moment something is known to change.
  private static func moments(
    from now: Date, to end: Date, in calendar: Calendar, _ inputs: WidgetInputs,
    _ status: LockStatus?
  ) -> [Date] {
    let step = Numbers.step
    let first = (now.timeIntervalSinceReferenceDate / step).rounded(.down) * step + step
    var moments = stride(from: first, to: end.timeIntervalSinceReferenceDate, by: step).map {
      Date(timeIntervalSinceReferenceDate: $0)
    }
    let night = Night(containing: now, in: calendar)
    let plan = DayPlan(inputs.day(at: now, in: calendar), calendar: calendar)
    let lines = [night, night.adding(1, in: calendar)].flatMap { plan.tonight($0)?.lines ?? [] }
    moments += lines.flatMap { [$0.at, $0.ends].compactMap { $0 } }
    moments += [status?.span?.unlock, inputs.answer?.lastNight?.unlock].compactMap { $0 }.flatMap {
      [Numbers.lightPartWayUp, Numbers.lightUp].map($0.addingTimeInterval)
    }
    if let span = status?.span {
      moments += [span.lock.addingTimeInterval(-3600), span.lock, span.unlock]
    }
    if case .locked(let locked) = status?.state, let undo = locked.undoUntil {
      moments.append(undo)
    }
    return [now] + Set(moments.filter { $0 > now && $0 < end }).sorted()
  }
}
