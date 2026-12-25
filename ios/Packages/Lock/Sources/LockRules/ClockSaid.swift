import Foundation
import Promises

/// How far the clock was from Greenwich at a moment, when the lock last looked. With it a time on the
/// clock can be found again after a flight, or after an iPhone update that brings new rules for a place.
struct ClockSaid: Codable, Equatable, Sendable {
  var at: Date
  var seconds: Int
}

extension LockBook {
  mutating func rememberTheClock(in calendar: Calendar) {
    let spans = [tonight?.span, tonight?.before?.span].compactMap { $0 }
    let moments =
      spans.flatMap { [$0.lock, $0.unlock] } + daytimeOn.map(\.span.unlock)
      + [night?.span.unlock].compactMap { $0 }
    said = Set(moments).sorted().map {
      ClockSaid(at: $0, seconds: calendar.timeZone.secondsFromGMT(for: $0))
    }
  }

  /// Times chosen on the clock stay those times: 10:40 pm is 10:40 pm where they land, and 7 am is
  /// 7 am when the rules of their own place change. Only a lock that's on when they fly somewhere else
  /// ends at the moment it was given.
  mutating func follow(to calendar: Calendar) {
    let new = calendar.timeZone
    let isElsewhere = zone.map { $0 != new.identifier } ?? false
    zone = new.identifier
    func moved(_ date: Date) -> Date {
      guard let was = said.first(where: { $0.at == date }) else { return date }
      func at(_ near: Date) -> Date { date + Double(was.seconds - new.secondsFromGMT(for: near)) }
      // Twice, because the clock can change between the two.
      return at(at(date))
    }
    // 14 hours in one place can be 15 where an hour comes twice.
    func moved(_ span: Span) -> Span {
      Span(lock: moved(span.lock), unlock: moved(span.unlock)).capped
    }

    if let tonight, tonight.night != night?.night {
      self.tonight?.span = moved(tonight.span)
      if let was = tonight.before?.span { self.tonight?.before?.span = moved(was) }
    }
    guard !isElsewhere else { return }
    if let on = night {
      let span = Span(lock: on.span.lock, unlock: moved(on.span.unlock)).capped
      night?.span = span
      if note?.planned == on.span { note?.planned = span }
      if tonight?.night == on.night, tonight?.span == on.span { tonight?.span = span }
    }
    for index in daytimeOn.indices {
      let span = daytimeOn[index].span
      daytimeOn[index].span = Span(lock: span.lock, unlock: moved(span.unlock)).capped
    }
  }
}
