import Foundation
import Promises

/// The phone, as the lock needs it. Everything here happens while one file is held, so two programs
/// never decide at once.
public protocol LockPhone {
  /// Leaves a mark that this wake began. True when the last one never ended.
  func began(_ wake: LockWake, at now: Date) -> Bool
  func ended()
  func read() -> LockRead
  /// False when it couldn't be saved.
  func write(_ book: LockBook, spare: LockSpare) -> Bool
  func runningTimers() -> [String]
  /// False when iPhone refused it. One with a name that's running takes its place.
  func start(_ timer: LockTimer) -> Bool
  func stop(_ names: [String])
  func set(_ shield: LockBook.Shield, _ apps: AppChoice)
  /// Whether iPhone still holds apps shut for this lock.
  func isShut() -> Bool
  func reading(for book: LockBook) -> LockReading
}

public enum LockRead {
  case book(LockBook, lost: [String])
  /// Written by a newer version of the app: read as well as it can be, and never written over.
  case newer(LockBook)
  /// Nothing is there. `hadOne` when something says there was.
  case none(LockSpare?, hadOne: Bool)
  /// It's there and can't be read now, such as before the phone is first unlocked after a restart.
  case unreadable(LockSpare?)
  /// The place both programs keep their files is missing.
  case nowhere
}

/// The one thing a wake needs when it can't read the rest: until when apps are locked.
public struct LockSpare: Codable, Equatable, Sendable {
  public var until: Date?
  public init(until: Date?) { self.until = until }
}

public struct LockResult {
  public var book: LockBook
  /// Nil when nothing was asked.
  public var answer: LockAnswer?
}

public struct LockRun<Phone: LockPhone> {
  let phone: Phone
  let calendar: Calendar

  public init(_ phone: Phone, in calendar: Calendar) {
    self.phone = phone
    self.calendar = calendar
  }

  /// Looks at the clock, does what was asked, and leaves the phone as it should be. `id` is new every
  /// time: it names an unlock's timers.
  @discardableResult
  public func wake(_ wake: LockWake, _ ask: LockAsk? = nil, id: UUID, at now: Date)
    -> LockResult?
  {
    let wasCutOff = phone.began(wake, at: now)
    defer { phone.ended() }
    switch phone.read() {
    case .nowhere: return nil
    case .unreadable(let spare):
      // It can only unlock, and only once the time is over.
      if isOver(spare, wake, at: now) { phone.set(.open, AppChoice()) }
      return nil
    case .none(let spare, let hadOne):
      guard wake == .app else {
        if hadOne, isOver(spare, wake, at: now) { phone.set(.open, AppChoice()) }
        return nil
      }
      var book = LockBook()
      if hadOne { book.startAfterLoss(spare, isShut: phone.isShut(), at: now, in: calendar) }
      return run(book, wake, ask, id, at: now)
    case .book(var book, let lost):
      if !lost.isEmpty { book.note(.fileLost, at: now, lost.joined(separator: ",")) }
      if wasCutOff { book.note(.wakeCutOff, at: now) }
      return run(book, wake, ask, id, at: now)
    case .newer(let book):
      // "It's urgent" always works. Anything else would be forgotten.
      let mayDo = ask == .command(.unlock(.urgent))
      guard ask != nil, !mayDo else { return run(book, wake, ask, id, at: now, saves: false) }
      var result = run(book, wake, nil, id, at: now, saves: false)
      result.answer = .refused(.readOnly, result.book.status(at: now, in: calendar))
      return result
    }
  }

  private func isOver(_ spare: LockSpare?, _ wake: LockWake, at now: Date) -> Bool {
    if let until = spare?.until { return now >= until }
    // These only ever start after an unlock time.
    if case .timer(let name, _) = wake { return name.hasPrefix("check.") || name.hasPrefix("end.") }
    return false
  }

  private func run(
    _ original: LockBook, _ wake: LockWake, _ ask: LockAsk?, _ id: UUID, at now: Date,
    saves: Bool = true
  ) -> LockResult {
    var before = original
    let there = Set(phone.runningTimers())
    before.timers.running.removeAll { !there.contains($0.timer.name) }
    before.take(phone.reading(for: before), at: now)
    before.timers.hear(wake, at: now)
    let missed = before.timers.missed(at: now, in: calendar)
    for name in missed { before.note(.wakeMissed, at: now, name) }

    var limits = Limits()
    var refused: Set<String> = []
    // iPhone's own answers decide this: what it refuses, nothing may lean on. Three limits at most.
    while true {
      var book = before
      book.settle(at: now, in: calendar, wake, limits)
      var done: LockBook.Done?
      if let ask {
        done = book.carryOut(ask, id: id, at: now, in: calendar, limits)
        book.settle(at: now, in: calendar, wake, limits)
      }
      startTimers(for: &book, again: !missed.isEmpty, keeping: before, &refused, there, at: now)
      before.timers = book.timers
      before.faults = book.faults
      if let stricter = stricter(limits, book, than: before, at: now) {
        limits = stricter
        continue
      }
      return finish(book, before, ask, done, there, at: now, saves: saves)
    }
  }

  /// Nothing locks without a timer that unlocks it, and nothing unlocks without one that locks again.
  private func stricter(_ limits: Limits, _ book: LockBook, than before: LockBook, at now: Date)
    -> Limits?
  {
    var new = limits
    if let on = book.night, before.night == nil, !book.isFreed(on.span, in: calendar) {
      new.mayLock = false
    }
    let daytimes = book.daytimeOn.filter { !before.isOn($0.id) }
    if !daytimes.allSatisfy({ book.isFreed($0.span, in: calendar) }) { new.mayLockDaytimes = false }
    if !book.unlockIsSafe(at: now, in: calendar) { new.mayUnlock = false }
    return new == limits ? nil : new
  }

  private func startTimers(
    for book: inout LockBook, again: Bool, keeping before: LockBook, _ refused: inout Set<String>,
    _ there: Set<String>, at now: Date
  ) {
    let wanted = book.wantedTimers(at: now, in: calendar)
    let names = Set(wanted.map(\.name))
    var count = there.union(book.timers.running.map(\.timer.name)).count
    var spare = book.timers.running.map(\.timer.name).filter { name in
      // Apps are open now, and this is what shuts them again.
      !names.contains(name) && !(before.unlock.map { name.contains($0.name) } ?? false)
    }
    // Left by an earlier version, and unknown to this one.
    spare += there.subtracting(names).subtracting(book.timers.running.map(\.timer.name)).sorted()

    for timer in wanted where !refused.contains(timer.name) {
      let isRunning = book.timers.isRunning(timer.name)
      let isFresh = book.timers.running.contains { $0.timer.name == timer.name && $0.since == now }
      if isRunning, !again || isFresh { continue }
      if !isRunning, count >= LockNumbers.timers, let old = spare.popLast() {
        phone.stop([old])
        book.timers.running.removeAll { $0.timer.name == old }
        count -= 1
      }
      if phone.start(timer) {
        if !isRunning { count += 1 }
        book.timers.running.removeAll { $0.timer.name == timer.name }
        book.timers.running.append(.init(timer: timer, since: now))
      } else {
        refused.insert(timer.name)
        book.note(.timerRefused, at: now, timer.name)
      }
    }
    book.timers.refused = refused.sorted()
  }

  /// The shield first, so what's written down never says more than was done.
  private func finish(
    _ book: LockBook, _ before: LockBook, _ ask: LockAsk?,
    _ done: LockBook.Done?, _ there: Set<String>, at now: Date,
    saves: Bool
  ) -> LockResult {
    var book = book
    let wanted = Set(book.wantedTimers(at: now, in: calendar).map(\.name))
    let old = there.union(book.timers.running.map(\.timer.name)).subtracting(wanted).sorted()
    let isDeleted = ask == .command(.deleteEverything)
    if isDeleted { book.access = before.access }
    book.timers.running.removeAll { !wanted.contains($0.timer.name) }

    phone.set(book.shield, book.apps)
    let isSaved = saves && phone.write(book, spare: LockSpare(until: book.lastUnlock))
    if !old.isEmpty { phone.stop(old) }

    let status = book.status(at: now, in: calendar)
    let answer = done.map { done -> LockAnswer in
      switch done {
      case .refused(let refusal): .refused(refusal, status)
      case _ where saves && !isSaved: .refused(.readOnly, status)
      case .now: .done(status)
      case .fromMorning: .fromMorning(status)
      }
    }
    return LockResult(book: book, answer: answer)
  }
}

extension LockBook {
  /// The file was lost. If iPhone still holds apps shut, that lock goes on to the end it was given, or
  /// as long as any lock may, and can be opened as always.
  mutating func startAfterLoss(
    _ spare: LockSpare?, isShut: Bool, at now: Date, in calendar: Calendar
  ) {
    note(.fileLost, at: now)
    guard isShut else { return }
    let end = min(spare?.until ?? .distantFuture, now + LockNumbers.longest)
    guard end > now else { return }
    night = NightOn(
      night: Night(containing: now, in: calendar), span: Span(lock: now, unlock: end), since: now)
  }
}
