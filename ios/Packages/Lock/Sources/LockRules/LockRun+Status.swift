import Foundation
import Promises

public struct LockResult {
  public var book: LockBook
  /// What's true after it, also when the file can't say so.
  public var status: LockStatus
  /// Nil when nothing was asked.
  public var answer: LockAnswer?
  /// It's written down and will lock, but not every timer is set. A look has to follow.
  package var isUnfinished = false
  /// Whether apps were left shut, and what the file says with that. Nil when it can't be read.
  package var isShut = false
  package var saved: LockBook?
}

extension LockRun {
  /// What's true now, from what was written down and from what iPhone holds shut. It changes nothing.
  public func status(at now: Date) -> LockStatus {
    let read = phone.peek()
    func says(_ written: LockBook) -> LockStatus {
      var book = written
      // It may be gone since the last look, and then that's what's wrong.
      let access = phone.reading(for: book).access
      if access != .allowed { book.access = access }
      // The end it will keep, also before the first look after a flight.
      book.follow(to: calendar)
      var status = book.status(
        at: now, in: calendar,
        isShut: access == .allowed && phone.isShut(among: read.shields, for: written))
      if status.canTellNext { status.next = book.nextLock(after: now, in: calendar) }
      return status
    }
    switch read {
    case .book(let book, _): return says(book)
    case .newer(let theirs, let mine): return says(theirs.with(mine))
    case .earlier, .none(_, hadOne: false): return nothing(at: now)
    case .none(let spare, _), .unreadable(let spare):
      return lost(phone.isShut(), until: spare?.until, at: now)
    case .nowhere: return lost(phone.isShut(), until: nil, at: now)
    }
  }

  /// For the widget, when the lock's own file is of no use. While apps are still shut it would be wrong,
  /// so then the widget is told nothing.
  func sayItCantLock(_ status: LockStatus, until end: Date, at now: Date) {
    guard case .broken = status.state else { return }
    phone.leave(
      WidgetAnswer(
        status, from: now - LockNumbers.justBefore, trueUntil: end,
        zone: calendar.timeZone.identifier))
  }

  func lost(_ isShut: Bool, until end: Date?, at now: Date) -> LockStatus {
    let access = phone.reading(for: LockBook()).access
    return .withoutFile(isShut, until: end, access, at: now)
  }

  private func nothing(at now: Date) -> LockStatus {
    var book = LockBook()
    book.access = phone.reading(for: book).access
    return book.status(at: now, in: calendar)
  }

  /// Opens every app at once, the earlier lock's too. It needs no file and no timer, and nothing that
  /// fails stops it.
  public func openAll() {
    phone.removeAnswer()
    phone.set([])
    phone.liftOld()
  }

  /// Opens every app, and leaves no file and no timer. It reads nothing first, so it does the same with
  /// a file that's lost, broken or from a newer version. The book goes before the timers: whatever
  /// stops this halfway, nothing says to lock.
  ///
  /// Another look may be asleep in the middle of a call, and shut an app when it wakes, long after. So while one
  /// is there a timer stays that has the lock looked at, and it's asked for before the book goes.
  func deleteEverything(at now: Date) -> LockResult {
    openAll()
    let others = phone.othersSince()
    func stopTimers() {
      let timers = phone.runningTimers()
      phone.stop(timers.filter { others == nil || !LockBook.isRetry($0) }.sorted())
    }
    if let others {
      lookAfterOthers(since: others, at: now)
      // Then the others go before the book, or that look takes it for one that was lost, whose lock stays on. If
      // this stops in between, it finds the book and goes on with it.
      if phone.runningTimers().contains(where: LockBook.isRetry) { stopTimers() }
    }
    let isGone = phone.forget()
    // Another look may have shut them since. The timers go last: without them nobody would ever open that.
    if phone.isShut() { openAll() }
    stopTimers()
    // There may have been no room for it before.
    if let others { lookAfterOthers(since: others, at: now) }
    let status = nothing(at: now)
    return LockResult(
      book: LockBook(), status: status,
      answer: isGone ? .done(status) : .refused(.readOnly, status))
  }

  /// This look couldn't be written down. A lock that's on stays on when the file already says so, to the
  /// same end, whatever else starts or ends beside it. What's open stays open: "It's urgent" may have
  /// opened it, and the file can't know.
  func unsaved(
    _ book: LockBook, _ written: LockBook, _ command: LockCommand?, at now: Date
  ) -> LockResult {
    var kept = book
    if kept.night?.span != written.night?.span { kept.night = nil }
    kept.daytimeOn.removeAll { on in
      !written.daytimeOn.contains { $0.id == on.id && $0.span == on.span }
    }
    if command == nil, !kept.shut.isEmpty, phone.isShut() {
      phone.set(kept.shut)
      return LockResult(
        book: kept, status: kept.status(at: now, in: calendar), isShut: true, saved: written)
    }
    phone.set([])
    // What the file goes on saying is that they're locked. Nil for the spare: that can't be written either.
    if let command { leaveWayOut(command, nil, at: whenAsked(by: now)) }
    let status = book.status(at: now, in: calendar).unsaved
    return LockResult(
      book: book, status: status, answer: command.map { _ in .done(status) }, saved: written)
  }

  /// This call won't come twice, and it couldn't be answered.
  func lookAgainSoon(at now: Date, after wait: TimeInterval = LockNumbers.retry) {
    let timer = LockBook.retry(at: now, after: wait, in: calendar)
    let old = phone.runningTimers().filter {
      $0.hasPrefix(LockBook.retryName) && $0 != timer.name
    }
    if isSet(timer) { phone.stop(old) }
  }

  /// iPhone has this timer, from before or from now.
  func isSet(_ timer: LockTimer) -> Bool {
    let running = phone.runningTimers()
    return running.contains(timer.name)
      || running.count < LockNumbers.timers && phone.start(timer)
  }

  /// The lock's file can't be read. What's shut stays shut only while iPhone has a timer that opens it.
  /// The ways out open it as always. `mayComeBack` is for a book that still says they're locked and may
  /// be read at the next look.
  func withoutFile(
    _ spare: LockSpare?, _ wake: LockWake, _ command: LockCommand?, at now: Date,
    mayComeBack: Bool = false
  ) -> LockResult {
    let wasShut = phone.isShut()
    let isWayOut = command?.isWayOut == true
    let staysShut = wasShut && !isWayOut && opensLater(spare?.until, wake, at: now)
    let wasOpened = isWayOut && !wasShut && isOpenForNow(at: now)
    if wasShut, !staysShut { phone.set([]) }
    if mayComeBack, let command, wasShut || wasOpened || command == .unlockForHelp {
      leaveWayOut(command, spare, at: whenAsked(by: now))
    }
    let status = lost(staysShut, until: spare?.until, at: now)
    return LockResult(
      book: LockBook(), status: status,
      answer: command.map { _ in
        guard isWayOut else { return .refused(.readOnly, status) }
        return wasShut || wasOpened || command == .unlockForHelp
          ? .done(status) : .refused(.notLocked, status)
      }, isShut: staysShut)
  }

  /// A new book for one that's lost. `aside` is where the old one went. Without room for the new one
  /// nothing they chose is kept, but apps that were shut are open.
  func beginAgain(_ command: LockCommand, _ id: UUID, at now: Date, _ aside: String?) -> LockResult
  {
    let wasShut = phone.isShut()
    var book = LockBook.afterLoss
    book.note(.fileLost, at: now)
    var result = run(book, .app, command, id, at: now)
    guard case .refused(.readOnly, let status) = result.answer else { return result }
    if let aside { phone.putBack(aside) }
    if wasShut, !phone.isShut() { result.answer = .done(status) }
    return result
  }

  private func opensLater(_ end: Date?, _ wake: LockWake, at now: Date) -> Bool {
    if let end {
      return end > now && end <= now + LockNumbers.longest
        && isSet(LockBook().endTimer(end, in: calendar))
    }
    // Nothing says when. These only ever start after an unlock time, and then apps open.
    func isAfterAnEnd(_ name: String) -> Bool { name.hasPrefix("check.") || name.hasPrefix("end.") }
    if case .timer(let name, _) = wake, isAfterAnEnd(name) { return false }
    return phone.runningTimers().contains(where: isAfterAnEnd)
  }
}
