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
  /// The newest night there's a record of: "last night", at any hour.
  private var newest: Night?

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
        dropLastNight()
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
    newest = days.last.flatMap(Self.night)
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

  private static func night(_ day: SleepDay) -> Night? {
    guard let zone = TimeZone(identifier: day.zone) else { return nil }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return Night(containing: day.asleep, in: calendar)
  }

  /// Last night, and a guess for tonight made from it. Before any look nobody knows which is which,
  /// so the last two go.
  private func dropLastNight() {
    guard let file, var book = file.read().value else { return }
    let gone = book.nights.suffix(2).map(\.night).filter { night in
      newest.map { night >= $0 } ?? true
    }
    for night in gone { book.drop(night) }
    _ = file.write(book)
  }
}
