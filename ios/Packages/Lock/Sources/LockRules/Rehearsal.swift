import Foundation
import Promises

extension LockRun {
  /// What a command would answer now, from the same rules it would go through, and the status after it.
  /// It changes nothing: no file, no timer and no shield. When it's really sent, iPhone can still
  /// refuse a timer it hasn't refused before, or the file may not save.
  public func would(_ command: LockCommand, id: UUID, at now: Date) -> LockAnswer {
    LockRun<Rehearsal<Phone>>(Rehearsal(phone), in: calendar)
      .wake(.app, command, id: id, at: now)?.answer ?? .refused(.readOnly, status(at: now))
  }
}

/// The phone as it is now, and from there on only in memory.
final class Rehearsal<Phone: LockPhone>: LockPhone {
  private let phone: Phone
  private var saved: LockRead
  private var timers: Set<String>
  private let refused: Set<String>
  /// Asked only when it matters: each is a call to another program, and a page is waiting.
  private lazy var isHeldShut = isStillShut()
  private lazy var isOldHeldShut = phone.isOldShut()

  init(_ phone: Phone) {
    self.phone = phone
    saved = phone.peek()
    timers = Set(
      saved.known.map(phone.runningTimers(for:)) ?? phone.runningTimers())
    // It would most likely refuse them again.
    refused = if case .book(let book, _) = saved { Set(book.timers.refused) } else { [] }
  }

  private func isStillShut() -> Bool {
    saved.known.map { phone.isShut(among: saved.shields, for: $0) } ?? phone.isShut()
  }

  func began(_ wake: LockWake, at now: Date) -> Bool { false }
  func ended() {}
  func read() -> LockRead { saved }
  func peek() -> LockRead { saved }
  func setAside() -> String? { "" }
  func putBack(_ aside: String) {}
  func asides() -> Set<Int> { [] }
  func removeAside(_ number: Int) {}
  func removeAnswer() {}
  func leave(_ answer: WidgetAnswer) {}
  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    if beside, case .newer(let theirs, _) = saved {
      saved = .newer(theirs, mine: book)
    } else {
      saved = .book(book, lost: [])
    }
    return true
  }
  func forget() -> Bool {
    saved = .none(nil, hadOne: false)
    return true
  }

  func runningTimers() -> [String] { Array(timers) }
  func start(_ timer: LockTimer) -> Bool {
    guard !refused.contains(timer.name),
      timers.contains(timer.name) || timers.count < LockNumbers.timers
    else { return false }
    timers.insert(timer.name)
    return true
  }
  func stop(_ names: [String]) { timers.subtract(names) }

  func liftOld() -> Bool {
    // The earlier lock is taken down before this one's first book.
    guard saved.known == nil else { return false }
    defer { isOldHeldShut = false }
    return isOldHeldShut
  }
  func isOldShut() -> Bool { isOldHeldShut }
  func set(_ apps: [AppChoice]) { isHeldShut = !apps.isEmpty }
  func isShut() -> Bool { isHeldShut }
  func reading(for book: LockBook) -> LockReading { phone.reading(for: book) }
  func clock(since began: Date) -> Date { phone.clock(since: began) }
}
