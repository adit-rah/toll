import Foundation
import Guess
import Promises
import SavedFiles
import Start

/// Writes down each evening's guess at the night, and later what happened. It shows nothing and says
/// nothing, and works only once taps have stopped.
public final class GuessKeeper: MadePart, WatchingPart {
  public var changed: () -> Void = {}
  private let file: (any Storing<GuessBook>)?
  private var seen: Seen?

  /// What there was to go on at the last look.
  private struct Seen: Equatable {
    let night: Night
    let isEvening: Bool
    let nights: Int
    let newest: Date?
  }

  public init(_ context: PartContext) {
    file = context.kept.flatMap {
      context.files.open(.guesses, in: $0, format: Format(new: GuessBook()))
    }
  }

  public func fill(_ snapshot: inout Snapshot) {}

  /// What's forgotten of the nights is forgotten here too.
  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    switch command {
    case .plan(.forgetEverything): drop()
    case .plan(.forget(let fact)):
      if fact.hasPrefix("lastNight") {
        dropNewest()
      } else if fact.hasPrefix("asleep") || fact.hasPrefix("awake")
        || fact == FactKey<[WakeUp]>.recentWakeUps.id
        || fact == FactKey<[SleepStart]>.recentSleepStarts.id
      {
        drop()
      }
    default: break
    }
    return nil
  }

  public func look(_ started: Started, _ snapshot: Snapshot) {
    guard let plan = started.plan else { return }
    look(plan.nightsRead(), at: snapshot.now, calendar: snapshot.calendar)
  }

  /// True when there was something new, so the file was looked at.
  @discardableResult
  func look(_ days: [SleepDay], at now: Date, calendar: Calendar) -> Bool {
    guard let file, !days.isEmpty else { return false }
    let new = Seen(
      night: Night(containing: now, in: calendar),
      isEvening: calendar.component(.hour, from: now) >= 12, nights: days.count,
      newest: days.last?.wake)
    guard new != seen else { return false }
    let was: GuessBook
    switch file.read() {
    case .nothing, .unreadable: was = GuessBook()
    case .value(let book), .part(let book, _): was = book
    // Asked again once it opens.
    case .shut: return true
    case .newer:
      seen = new
      return true
    }
    var book = was
    book.score(at: now, from: days, calendar: calendar)
    book.guess(at: now, from: days, calendar: calendar)
    // One that couldn't be read is kept beside the new one.
    if book == was || file.write(book) == .saved || file.triesAgain { seen = new }
    return true
  }

  public func forget() async { seen = nil }

  private func drop() {
    file?.delete()
    seen = nil
  }

  private func dropNewest() {
    guard let file, var book = file.read().value, let night = book.nights.last?.night else {
      return
    }
    book.drop(night)
    _ = file.write(book)
  }
}
