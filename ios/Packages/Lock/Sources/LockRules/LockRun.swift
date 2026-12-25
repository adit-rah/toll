import Foundation
import Promises

/// The phone, as the lock needs it. Everything here happens while one file is held, so two programs
/// never decide at once.
public protocol LockPhone {
  /// Leaves a mark that this wake began. True when the last one never ended.
  func began(_ wake: LockWake, at now: Date) -> Bool
  func ended()
  /// What couldn't be read is put aside first.
  func read() -> LockRead
  /// The same, touching nothing.
  func peek() -> LockRead
  /// False when it couldn't be saved. `beside` is for a file of this version's own, next to the one a
  /// newer version wrote.
  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool
  func runningTimers() -> [String]
  /// False when iPhone refused it. One with a name that's running takes its place.
  func start(_ timer: LockTimer) -> Bool
  func stop(_ names: [String])
  /// Lifts what the lock before this one holds shut (`OldNames.shields`), and nothing else.
  func liftOld()
  /// `apps` is one choice for each lock that's on: iPhone keeps an app shut while any of them has it.
  func set(_ shield: LockBook.Shield, _ apps: [AppChoice])
  /// Whether iPhone still holds apps shut for this lock.
  func isShut() -> Bool
  func reading(for book: LockBook) -> LockReading
}

public enum LockRead {
  case book(LockBook, lost: [String])
  /// Written by a newer version of the app: read as well as it can be, and never written over. `mine` is
  /// what this version kept beside it.
  case newer(LockBook, mine: LockBook?)
  /// Nothing of this lock is there yet, and the one before it left its files. The app reads those and
  /// calls `begin`.
  case earlier
  /// Nothing is there. `hadOne` when something says there was.
  case none(LockSpare?, hadOne: Bool)
  /// It's there and can't be read now, such as before the phone is first unlocked after a restart.
  case unreadable(LockSpare?)
  /// The place both programs keep their files is missing.
  case nowhere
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
  public func wake(_ wake: LockWake, _ command: LockCommand? = nil, id: UUID, at now: Date)
    -> LockResult?
  {
    let wasCutOff = phone.began(wake, at: now)
    defer { phone.ended() }
    switch phone.read() {
    case .nowhere: return withoutFile(nil, command, at: now)
    case .unreadable(let spare):
      // By itself it can only unlock, and only once the time is over.
      if isOver(spare, wake, at: now) {
        phone.set(.open, [])
      } else {
        lookAgainSoon(at: now)
      }
      return withoutFile(spare, command, at: now)
    case .none(let spare, let hadOne):
      // Only a person starts a new one.
      guard wake == .app || command != nil else {
        if hadOne, isOver(spare, wake, at: now) { phone.set(.open, []) }
        return nil
      }
      var book = LockBook()
      if hadOne, phone.isShut() {
        book.startAfterLoss(spare, phone.runningTimers(), at: now, in: calendar)
      } else if hadOne {
        book.note(.fileLost, at: now)
        book.appsVoid = true
      }
      return run(book, wake, command, id, at: now)
    case .book(var book, let lost):
      if !lost.isEmpty { book.note(.fileLost, at: now, lost.joined(separator: ",")) }
      if wasCutOff { book.note(.wakeCutOff, at: now) }
      return run(book, wake, command, id, at: now)
    case .earlier:
      endOld()
      return nil
    case .newer(let theirs, let mine):
      let book = theirs.with(mine)
      guard let command, command.lasts else {
        return run(book, wake, command, id, at: now, beside: true)
      }
      // It belongs in the file this one can't write.
      var result = run(book, wake, nil, id, at: now, beside: true)
      result.answer = .refused(.readOnly, result.book.status(at: now, in: calendar))
      return result
    }
  }

  /// The first look for someone who had the lock before this one. Nothing locks before the next lock
  /// time.
  @discardableResult
  public func begin(with start: LockStart, id: UUID, at now: Date) -> LockResult? {
    guard case .earlier = phone.read() else { return wake(.app, id: id, at: now) }
    _ = phone.began(.app, at: now)
    defer { phone.ended() }
    let result = run(LockBook(start, at: now, in: calendar), .app, nil, id, at: now)
    endOld()
    return result
  }

  /// Takes down the earlier lock's shields and timers by their own names, and nothing of this one's.
  private func endOld() {
    phone.liftOld()
    let old = phone.runningTimers().filter(OldNames.isTimer)
    if !old.isEmpty { phone.stop(old.sorted()) }
  }

  /// This call won't come twice, and it couldn't be answered.
  private func lookAgainSoon(at now: Date) {
    let running = phone.runningTimers()
    let timer = LockBook.retry(at: now, in: calendar)
    guard running.count < LockNumbers.timers, !running.contains(timer.name) else { return }
    if phone.start(timer) {
      phone.stop(running.filter { $0.hasPrefix(LockBook.retryName) })
    }
  }

  private func isOver(_ spare: LockSpare?, _ wake: LockWake, at now: Date) -> Bool {
    if let until = spare?.until { return now >= until }
    // These only ever start after an unlock time.
    if case .timer(let name, _) = wake { return name.hasPrefix("check.") || name.hasPrefix("end.") }
    return false
  }

  private func run(
    _ original: LockBook, _ wake: LockWake, _ command: LockCommand?, _ id: UUID, at now: Date,
    beside: Bool = false
  ) -> LockResult {
    var before = original
    var there = Set(phone.runningTimers())
    // One of them just called. Starting the ones that have begun again would only make them all call
    // again, so those are left, and the ones still to come are started afresh.
    before.timers.isUnsure = wake.isTimer && there.isEmpty
    if before.timers.isUnsure {
      there = Set(before.timers.running.map(\.timer).filter { !$0.isAhead(of: now) }.map(\.name))
    }
    before.timers.running.removeAll { !there.contains($0.timer.name) }
    before.take(phone.reading(for: before), at: now)
    before.follow(to: calendar)
    let now = before.timers.meant(by: wake, at: now, in: calendar)
    before.timers.hear(wake, at: now)
    let missed = before.timers.missed(at: now, in: calendar)
    for name in missed { before.note(.wakeMissed, at: now, name) }

    var limits = Limits()
    var refused: Set<String> = []
    // iPhone's own answers decide this: what it refuses, nothing may lean on. Five limits at most.
    while true {
      var book = before
      book.settle(at: now, in: calendar, wake, limits)
      var done: LockBook.Done?
      if let command {
        done = book.carryOut(command, id: id, at: now, in: calendar, limits)
        book.settle(at: now, in: calendar, wake, limits)
      }
      startTimers(for: &book, again: !missed.isEmpty, keeping: before, &refused, there, at: now)
      before.timers = book.timers
      before.faults = book.faults
      if let stricter = stricter(limits, book, than: before, at: now) {
        limits = stricter
        continue
      }
      var without = before
      without.settle(at: now, in: calendar, wake, limits)
      return finish(
        book, before, command, done, there, at: now, beside: beside, otherwise: without)
    }
  }

  /// Nothing locks without a timer that unlocks it, and nothing unlocks without one that locks again.
  private func stricter(_ limits: Limits, _ book: LockBook, than before: LockBook, at now: Date)
    -> Limits?
  {
    var new = limits
    if let on = book.night, !book.isFreed(on.span, at: now, in: calendar) {
      if before.night == nil { new.mayLock = false } else { new.mayStay = false }
    }
    for on in book.daytimeOn where !book.isFreed(on.span, at: now, in: calendar) {
      if before.isOn(on.id) { new.mayDaytimesStay = false } else { new.mayLockDaytimes = false }
    }
    if book.unlock?.hasNoTimer != true, !book.unlockIsSafe(at: now, in: calendar) {
      new.mayUnlock = false
    }
    return new == limits ? nil : new
  }

  private func startTimers(
    for book: inout LockBook, again: Bool, keeping before: LockBook, _ refused: inout Set<String>,
    _ there: Set<String>, at now: Date
  ) {
    let wanted = book.wantedTimers(at: now, in: calendar)
    let names = Set(wanted.map(\.name))
    // Started by a look that couldn't be saved. Its name says all of it, and starting it again would
    // wake the lock again, without end.
    for timer in wanted where there.contains(timer.name) && !book.timers.isRunning(timer.name) {
      book.timers.running.append(.init(timer: timer, since: now))
    }
    var count = there.union(book.timers.running.map(\.timer.name)).count
    var spare = book.timers.running.map(\.timer.name).filter { name in
      // Apps are open now, and this is what shuts them again.
      !names.contains(name) && !(before.unlock.map { name.contains($0.name) } ?? false)
    }
    // Unknown to this version.
    spare += there.subtracting(names).subtracting(book.timers.running.map(\.timer.name)).sorted()

    for timer in wanted where !refused.contains(timer.name) {
      let isRunning = book.timers.running.contains { $0.timer == timer }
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

  /// Shut first and written down after, so nothing says "locked" before it is. Opening for a while is
  /// the other way round, for the same reason.
  private func finish(
    _ book: LockBook, _ before: LockBook, _ command: LockCommand?,
    _ done: LockBook.Done?, _ there: Set<String>, at now: Date,
    beside: Bool, otherwise: LockBook
  ) -> LockResult {
    var book = book
    let wanted = Set(book.wantedTimers(at: now, in: calendar).map(\.name))
    let unwanted = there.union(book.timers.running.map(\.timer.name)).subtracting(wanted)
    if command == .deleteEverything { book.access = before.access }
    book.timers.running.removeAll { unwanted.contains($0.timer.name) }

    let writesFirst = book.unlock?.isOpen == true
    if !writesFirst { phone.set(book.shield, book.shut) }
    book.isLeftShut = book.shield == .leave && phone.isShut()
    let isSaved =
      phone.write(book, spare: LockSpare(until: book.lastUnlock), beside: beside)
    // Forgotten at the next look, so it's undone now. The ways out open apps whatever happens.
    let isUndone = command.map { !isSaved && !$0.isWayOut } ?? false
    if isUndone { book = otherwise }
    if writesFirst || isUndone { phone.set(book.shield, book.shut) }
    if isUndone { book.isLeftShut = book.shield == .leave && phone.isShut() }
    // The first look was stopped before the old lock was gone.
    if isSaved, there.contains(where: OldNames.isTimer) { phone.liftOld() }
    // Unsaved, the next look starts from what was there, so every timer it knew stays too.
    if isSaved, !unwanted.isEmpty { phone.stop(unwanted.sorted()) }

    let isKept = isSaved || command?.isWayOut != true || done != .now
    let status = book.status(at: now, in: calendar, isKept: isKept)
    let answer = done.map { done -> LockAnswer in
      switch done {
      case .refused(let refusal): .refused(refusal, status)
      case _ where isUndone: .refused(.readOnly, status)
      case .now: .done(status)
      case .fromMorning: .fromMorning(status)
      }
    }
    return LockResult(book: book, answer: answer)
  }
}
