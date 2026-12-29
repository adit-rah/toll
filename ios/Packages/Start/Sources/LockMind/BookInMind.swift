import Foundation
import LockRules
import Promises
import Start
import Synchronization

/// The lock's own rules over its book, with iPhone as the book last found it.
public final class BookInMind: LockInMind {
  private let book: LockBook
  private let calendar: Calendar
  private let written = Mutex<Written?>(nil)

  /// Nil for a book that has nothing in it: there may be a file that can't be read, and only the lock knows.
  public init?(_ book: LockBook, in calendar: Calendar) {
    guard book != LockBook() else { return nil }
    (self.book, self.calendar) = (book, calendar)
  }

  /// Nothing is written, so no wake has to be told from another.
  private static let wake = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))

  private var run: LockRun<PhoneInMind> { run(asked: nil) }
  private func run(asked: Date?) -> LockRun<PhoneInMind> {
    LockRun(PhoneInMind(book, known), in: calendar, asked: asked)
  }

  public func status(at now: Date) -> LockStatus { run.status(at: now) }

  public func after(_ command: LockCommand, at now: Date, asked: Date) -> (
    lock: any LockInMind, answer: LockAnswer
  )? {
    guard let result = run(asked: asked).wake(.app, command, id: Self.wake, at: now),
      let answer = result.answer, let lock = BookInMind(result.book, in: calendar)
    else { return nil }
    return (lock, answer)
  }

  public func looked(at now: Date) -> (any LockInMind)? {
    run.wake(.app, id: Self.wake, at: now).flatMap { BookInMind($0.book, in: calendar) }
  }

  public func isSame(as other: any LockInMind) -> Bool { (other as? BookInMind)?.book == book }

  public var notes: LockNotes {
    LockNotes(
      usual: known.usual, rules: known.rules, daytime: known.daytime, nights: known.nights,
      places: known.places)
  }

  /// What the book says of itself only where it's written down.
  fileprivate struct Written: Decodable {
    var usual: UsualHours?
    var rules: NightRules
    var daytime: [DaytimeLock]
    var nights: [NightRecord]
    var places: [SavedPlace]
    var access: Access
    var appsReadable: Bool
    var daytimeAppsGone: Set<UUID>
  }
  private var known: Written {
    written.withLock { written in
      if let written { return written }
      let read = (try? JSONEncoder().encode(book)).flatMap {
        try? JSONDecoder().decode(Written.self, from: $0)
      }
      // Without it, access reads as gone, which locks nothing and is never like what the lock says.
      let now =
        read
        ?? Written(
          rules: NightRules(), daytime: [], nights: [], places: [], access: .off,
          appsReadable: false, daytimeAppsGone: [])
      written = now
      return now
    }
  }
}

/// An iPhone that is as the book says, and takes every timer.
private final class PhoneInMind: LockPhone {
  private var book: LockBook
  private let known: BookInMind.Written
  private var timers: Set<String>
  private var isHeldShut: Bool

  init(_ book: LockBook, _ known: BookInMind.Written) {
    (self.book, self.known) = (book, known)
    timers = Set(book.timerNames)
    isHeldShut = !book.shut.isEmpty
  }

  func began(_ wake: LockWake, at now: Date) -> Bool { false }
  func ended() {}
  func read() -> LockRead { .book(book, lost: []) }
  func peek() -> LockRead { read() }
  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    self.book = book
    return true
  }
  func forget() -> Bool { false }
  func setAside() -> String? { nil }
  func putBack(_ aside: String) {}
  func asides() -> Set<Int> { [] }
  func removeAside(_ number: Int) {}
  func removeAnswer() {}
  func leave(_ answer: WidgetAnswer) {}
  func runningTimers() -> [String] { Array(timers) }
  func start(_ timer: LockTimer) -> Bool {
    guard timers.contains(timer.name) || timers.count < Self.mostTimers else { return false }
    timers.insert(timer.name)
    return true
  }
  func stop(_ names: [String]) { timers.subtract(names) }
  func liftOld() -> Bool { false }
  func isOldShut() -> Bool { false }
  func set(_ apps: [AppChoice]) { isHeldShut = !apps.isEmpty }
  func isShut() -> Bool { isHeldShut }
  func reading(for book: LockBook) -> LockReading {
    LockReading(
      access: known.access, appsReadable: known.appsReadable,
      daytimeAppsGone: known.daytimeAppsGone, choicesAreVoid: known.access == .off)
  }

  /// iPhone takes 20 in all.
  private static let mostTimers = 20
}
