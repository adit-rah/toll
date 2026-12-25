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
  /// Takes away every file of this lock's, the book first. False when one is still there.
  func forget() -> Bool
  func runningTimers() -> [String]
  /// False when iPhone refused it. One with a name that's running takes its place.
  func start(_ timer: LockTimer) -> Bool
  func stop(_ names: [String])
  /// Lifts what the lock before this one holds shut (`OldNames.shields`), and nothing else. True when it
  /// held any.
  @discardableResult
  func liftOld() -> Bool
  /// Shuts these apps and opens every other. One choice for each lock that's on: iPhone keeps an app
  /// shut while any of them has it.
  func set(_ apps: [AppChoice])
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
  /// Nothing is there. `hadOne` when something says there was. Otherwise the app calls `begin`.
  case none(LockSpare?, hadOne: Bool)
  /// It's there and can't be read now, such as before the phone is first unlocked after a restart.
  case unreadable(LockSpare?)
  /// The place both programs keep their files is missing.
  case nowhere

  /// This lock has never been here.
  package var isFirst: Bool {
    switch self {
    case .earlier, .none(_, hadOne: false): true
    case .book, .newer, .none, .unreadable, .nowhere: false
    }
  }

  fileprivate func mayHaveOld(_ wake: LockWake) -> Bool {
    switch self {
    case .book, .newer: false
    case .earlier: wake != .app
    case .none, .unreadable, .nowhere: true
    }
  }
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
    if command == .deleteEverything { return deleteEverything(at: now) }
    // The book knows nothing of these, and a way out leaves no shield of ours.
    let hasOpenedOld = command?.isWayOut == true && phone.liftOld()
    var result = look(wake, command, wasCutOff, id: id, at: now)
    if hasOpenedOld, case .refused(.notLocked, let status) = result?.answer {
      result?.answer = .done(status)
    }
    return result
  }

  private func look(
    _ wake: LockWake, _ command: LockCommand?, _ wasCutOff: Bool, id: UUID, at now: Date
  )
    -> LockResult?
  {
    let read = phone.read()
    // Nothing else will ever open what the earlier lock shut. Only the app waits, to read what that one
    // left, and ends it in `begin`.
    if read.mayHaveOld(wake) { endOld() }
    switch read {
    case .nowhere: return withoutFile(nil, wake, command, at: now)
    case .unreadable(let spare):
      lookAgainSoon(at: now)
      return withoutFile(spare, wake, command, at: now)
    case .none(let spare, let hadOne):
      var book = hadOne ? LockBook.afterLoss : LockBook()
      if hadOne { book.note(.fileLost, at: now) }
      if hadOne, phone.isShut() {
        let result = withoutFile(spare, wake, command, at: now)
        if phone.isShut() { return result }
        // They're open, and someone has to be told why.
        var started = run(book, wake, nil, id, at: now)
        started.answer = result.answer
        return started
      }
      // Only `begin` starts a new one. A command that was on its way when everything was deleted would
      // write some of it down again.
      guard hadOne else { return command.map { withoutFile(nil, wake, $0, at: now) } }
      guard command != nil || wake == .app else { return nil }
      return run(book, wake, command, id, at: now)
    case .book(var book, let lost):
      if !lost.isEmpty { book.note(.fileLost, at: now, lost.joined(separator: ",")) }
      if wasCutOff { book.note(.wakeCutOff, at: now) }
      return run(book, wake, command, id, at: now, wasCutOff: wasCutOff)
    case .earlier:
      guard let command, command.isWayOut else { return nil }
      return withoutFile(nil, wake, command, at: now)
    case .newer(let theirs, let mine):
      let book = theirs.with(mine)
      guard let command, command.lasts else {
        return run(book, wake, command, id, at: now, beside: true)
      }
      // It belongs in the file this one can't write.
      var result = run(book, wake, nil, id, at: now, beside: true)
      result.answer = .refused(.readOnly, result.status)
      return result
    }
  }

  /// The first look on this phone, with whatever is known already. Nothing locks before the next lock
  /// time.
  @discardableResult
  public func begin(with start: LockStart, id: UUID, at now: Date) -> LockResult? {
    guard phone.read().isFirst else { return wake(.app, id: id, at: now) }
    _ = phone.began(.app, at: now)
    defer { phone.ended() }
    // Before there's a book: with one, nobody looks for the earlier lock again.
    endOld()
    return run(LockBook(start, at: now, in: calendar), .app, nil, id, at: now)
  }

  /// Takes down the earlier lock's shields and timers by their own names, and nothing of this one's.
  private func endOld() {
    phone.liftOld()
    let old = phone.runningTimers().filter(OldNames.isTimer)
    if !old.isEmpty { phone.stop(old.sorted()) }
  }

  private func run(
    _ original: LockBook, _ wake: LockWake, _ command: LockCommand?, _ id: UUID, at now: Date,
    beside: Bool = false, wasCutOff: Bool = false, isAgain: Bool = false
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
    let reading = phone.reading(for: before)
    let ahead = before.isAhead(reading, at: now)
    before.take(reading, at: now, in: calendar)
    before.follow(to: calendar)
    let now = LockBook.meant(
      byWayOut: wake, at: before.timers.meant(by: wake, at: now, in: calendar))
    before.timers.hear(wake, at: now)
    there.formUnion(LockBook.wayOut(calling: wake))
    // Then someone may have used the way out, and nothing here says so. Changing nothing is safe.
    let isBlind = before.timers.isUnsure && there.allSatisfy { LockBook.endOfWayOut($0) == nil }
    before.takeWayOuts(there, ahead: ahead, id: id, at: now)
    let missed = before.timers.missed(at: now, in: calendar)
    for name in missed where before.unlock?.hides(name) != true {
      before.note(.wakeMissed, at: now, name)
    }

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
      let keeps = isBlind && !wasCutOff && book.shut == original.shut
      if let result = finish(book, done, there, keeps: keeps, at: now, beside: beside) {
        guard !isAgain, !book.shut.isEmpty, isOpenedMeanwhile(there) else { return result }
        var again = run(result.book, wake, nil, id, at: now, beside: beside, isAgain: true)
        again.answer = result.answer
        return again
      }
      guard let command, !command.isWayOut else {
        return unsaved(book, original, command, at: now)
      }
      var result = run(original, wake, nil, id, at: now, beside: beside)
      result.answer = .refused(.readOnly, result.status)
      return result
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
    // It locks again as well, until this unlock's own timer runs.
    spare.removeAll { LockBook.endOfWayOut($0) != nil }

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
        if book.unlock?.hides(timer.name) != true { book.note(.timerRefused, at: now, timer.name) }
      }
    }
    book.timers.refused = refused.sorted()
  }

  /// Apps are shut only when that's written down, and only then does anyone know when to open them.
  /// Opening comes before the writing and shutting after it, so a look that's cut off leaves them open.
  /// Nil when it couldn't be written down.
  private func finish(
    _ book: LockBook, _ done: LockBook.Done?, _ there: Set<String>, keeps: Bool, at now: Date,
    beside: Bool
  ) -> LockResult? {
    var book = book
    let wanted = Set(book.wantedTimers(at: now, in: calendar).map(\.name))
    var unwanted = there.union(book.timers.running.map(\.timer.name)).subtracting(wanted)
    if let open = book.unlock, open.hasNoTimer {
      unwanted = unwanted.filter { (LockBook.endOfWayOut($0) ?? .distantFuture) > open.locksAgain }
    }
    book.timers.running.removeAll { unwanted.contains($0.timer.name) }
    book.rememberTheClock(in: calendar)

    if book.shut.isEmpty { phone.set([]) }
    // The first look was stopped before the old lock was gone.
    if there.contains(where: OldNames.isTimer) { phone.liftOld() }
    // Without it the next look starts from what was there, so every timer that knew stays too.
    guard phone.write(book, spare: LockSpare(until: book.lastUnlock), beside: beside) else {
      return nil
    }
    if !keeps { phone.set(book.shut) }
    if !unwanted.isEmpty { phone.stop(unwanted.sorted()) }

    let status = book.status(at: now, in: calendar)
    let answer = done.map { done -> LockAnswer in
      switch done {
      case .refused(let refusal): .refused(refusal, status)
      case .now: .done(status)
      case .fromMorning: .fromMorning(status)
      }
    }
    return LockResult(book: book, status: status, answer: answer)
  }
}
