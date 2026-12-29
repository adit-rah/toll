import Foundation
import Promises

public struct LockRun<Phone: LockPhone> {
  let phone: Phone
  let calendar: Calendar
  /// Whether a look by the app also opens shields the book knows nothing of. A timer's always does.
  let opensStrays: Bool

  public init(_ phone: Phone, in calendar: Calendar, opensStrays: Bool = true) {
    self.phone = phone
    self.calendar = calendar
    self.opensStrays = opensStrays
  }

  /// Looks at the clock, does what was asked, and leaves the phone as it should be. `id` is new every
  /// time: it names an unlock's timers.
  @discardableResult
  public func wake(_ wake: LockWake, _ command: LockCommand? = nil, id: UUID, at now: Date)
    -> LockResult?
  {
    let wasCutOff = phone.began(wake, at: now)
    defer { phone.ended() }
    // Before anything changes. If the program stops, or there's no room for a new one, the widget finds
    // nothing, and never something old.
    phone.removeAnswer()
    if command == .deleteEverything { return deleteEverything(at: now) }
    var result = look(wake, command, wasCutOff, id: id, at: now)
    // The book knows nothing of these, and a way out leaves no shield of ours. After what's shut now:
    // that can't wait for them.
    let hasOpenedOld = command?.isWayOut == true && phone.liftOld()
    if hasOpenedOld, case .refused(.notLocked, let status) = result?.answer {
      result?.answer = .done(status)
    }
    if let done = result, done.answer?.status.canTellNext == true {
      result?.answer = done.answer?.saying(next: done.book.nextLock(after: now, in: calendar))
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
    case .nowhere: return withoutFile(nil, wake, command, at: now, mayComeBack: true)
    case .unreadable(let spare):
      // Someone is at the phone, so it has been unlocked since it was restarted, and this file still
      // can't be opened. It's kept, and they begin again.
      if wake == .app, let command, command.beginsAgain(isShut: phone.isShut()),
        let aside = phone.setAside()
      {
        return beginAgain(command, id, at: now, aside)
      }
      lookAgainSoon(at: now)
      let result = withoutFile(spare, wake, command, at: now, mayComeBack: true)
      // By then it may open.
      sayItCantLock(result.status, until: now + LockNumbers.retry, at: now)
      return result
    case .none(let spare, let hadOne):
      var book = hadOne ? LockBook.afterLoss : LockBook()
      if hadOne { book.note(.fileLost, at: now) }
      if hadOne, phone.isShut(), command?.beginsAgain(isShut: true) != true {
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
      guard command != nil || wake == .app else {
        // With nothing at all left, everything may have been deleted, and then nothing is written.
        if spare != nil {
          sayItCantLock(lost(false, until: nil, at: now), until: .distantFuture, at: now)
        }
        return nil
      }
      if let command, phone.isShut() { return beginAgain(command, id, at: now, nil) }
      return run(book, wake, command, id, at: now)
    case .book(var book, let lost):
      if !lost.isEmpty {
        book.note(.fileLost, at: now, lost.joined(separator: ","))
        // With no room left, the newest file takes the place of the last one.
        book.asides[LockNumbers.asides] = nil
      }
      if wasCutOff { book.note(.wakeCutOff, at: now) }
      return run(
        book, wake, command, id, at: now, wasCutOff: wasCutOff, shields: read.shields)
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
    phone.removeAnswer()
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

  func run(
    _ original: LockBook, _ wake: LockWake, _ command: LockCommand?, _ id: UUID, at now: Date,
    beside: Bool = false, wasCutOff: Bool = false, isAgain: Bool = false,
    shields: Int = LockNumbers.shields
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
    // What was written last before a restart may be lost, and a look that was cut off may not have got to
    // the shields.
    let hasRestarted = before.clock?.ticks?.boot != reading.ticks?.boot
    let mayBeStrays = wasCutOff || hasRestarted || wake.isTimer || command == nil && opensStrays
    before.take(reading, at: now, in: calendar)
    before.follow(to: calendar)
    let now = LockBook.meant(
      byWayOut: wake, at: before.timers.meant(by: wake, at: now, in: calendar))
    before.timers.hear(wake, at: now)
    there.formUnion(LockBook.wayOut(calling: wake))
    // Then someone may have used the way out, and nothing here says so. Changing nothing is safe.
    let isBlind = before.timers.isUnsure && there.allSatisfy { LockBook.endOfWayOut($0) == nil }
    before.takeWayOuts(
      there.union(phone.wayOutBeside().map { [$0] } ?? []), ahead: ahead, id: id,
      at: max(now, phone.clock(since: now)), in: calendar)
    let missed = before.timers.missed(at: now, in: calendar)
    for name in missed where before.unlock?.hides(name) != true {
      before.note(.wakeMissed, at: now, name)
    }

    // Only the app: an extension has little time.
    let old = wake == .app && !isAgain ? before.ageAsides(phone.asides(), at: now) : []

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
      let opens = Opens(
        among: max(shields, book.shields), allFirst: command?.isWayOut == true, strays: mayBeStrays)
      if let result = finish(book, done, there, opens, keeps: keeps, at: now, beside: beside) {
        for number in old { phone.removeAside(number) }
        guard !isAgain, !book.shut.isEmpty, isOpenedMeanwhile(there) else { return result }
        var again = run(
          result.book, wake, nil, id, at: now, beside: beside, isAgain: true, shields: shields)
        again.answer = result.answer
        return again
      }
      guard let command, !command.isWayOut else {
        return unsaved(book, original, command, at: now)
      }
      var result = run(original, wake, nil, id, at: now, beside: beside, shields: shields)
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
      var taken: LockTimer? = timer
      if !phone.start(timer) {
        refused.insert(timer.name)
        if book.unlock?.hides(timer.name) != true { book.note(.timerRefused, at: now, timer.name) }
        taken = isRunning ? nil : anotherShape(of: timer, for: &book, &refused)
      }
      guard let taken else { continue }
      if !isRunning { count += 1 }
      book.timers.running.removeAll { $0.timer.name == taken.name }
      book.timers.running.append(.init(timer: taken, since: now))
    }
    book.timers.refused = refused.sorted()
  }

  /// Which shields are opened, of those that aren't to be shut.
  private struct Opens {
    var among: Int
    /// For a way out: all of them, before anything else is asked or written.
    var allFirst: Bool
    var strays: Bool
  }

  /// Opens what may still be shut, and says whether any still is.
  private func open(_ book: LockBook, _ opens: Opens) -> Bool {
    if opens.allFirst {
      phone.set([])
    } else if phone.isShut(among: opens.among, for: book) {
      phone.set([], among: opens.among)
    } else {
      return false
    }
    return phone.isShut(among: opens.among, for: book)
  }

  /// Apps are shut only when that's written down, and only then does anyone know when to open them.
  /// Opening comes before the writing and shutting after it, so a look that's cut off leaves them open.
  /// Nil when it couldn't be written down.
  private func finish(
    _ book: LockBook, _ done: LockBook.Done?, _ there: Set<String>, _ opens: Opens, keeps: Bool,
    at now: Date, beside: Bool
  ) -> LockResult? {
    var book = book
    let wanted = Set(book.wantedTimers(at: now, in: calendar).map(\.name))
    var unwanted = there.union(book.timers.running.map(\.timer.name)).subtracting(wanted)
    unwanted = unwanted.filter { !book.isWorthKeeping($0) }
    book.timers.running.removeAll { unwanted.contains($0.timer.name) }
    book.rememberTheClock(in: calendar)

    let isOpen = book.shut.isEmpty && !open(book, opens)
    // The first look was stopped before the old lock was gone.
    if there.contains(where: OldNames.isTimer) { phone.liftOld() }
    // Without it the next look starts from what was there, so every timer that knew stays too.
    guard phone.write(book, spare: LockSpare(until: book.lastUnlock), beside: beside) else {
      return nil
    }
    if !keeps, !isOpen { phone.set(book.shut, among: opens.among) }
    if !keeps, opens.strays { phone.openStrays(from: opens.among) }
    if !unwanted.isEmpty { phone.stop(unwanted.sorted()) }

    // Kept as they were, apps can be open though the file says locked.
    let isShut = !isOpen && phone.isShut(among: opens.among, for: book)
    if let answer = book.answer(at: now, in: calendar, isShut: isShut) { phone.leave(answer) }
    let status = book.status(at: now, in: calendar, isShut: isShut)
    let answer = done.map { done -> LockAnswer in
      switch done {
      case .refused(let refusal): .refused(refusal, status)
      case .now: .done(status)
      case .fromMorning: .fromMorning(status)
      }
    }
    return LockResult(
      book: book, status: status, answer: answer, isShut: isShut, saved: beside ? nil : book)
  }
}
