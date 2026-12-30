import Foundation
import LockRules
import Promises

/// One look at the lock, beside others. The files are held only to read or write them, never during a call to
/// iPhone, which may take for ever: then the others go on. So the book is written only over the one that was
/// read, nothing is asked of iPhone for a book that's been replaced or whose time is over, and after its last
/// call each look that wasn't alone checks the phone against the newest book. Whoever changes something last
/// also checks last, so that it ends right in every order. What tells one book from the next is the stamp the
/// disk gives the file (`LockDisk.stamp`), not a number in it that counts: every write is a new file.
final class LookTurn {
  private struct Mark: Codable {
    var id: UUID
    var since: Date
    /// The way out that asks no lock, when it was still opening apps. It may be asleep in the middle of that,
    /// and open one with its next call.
    var wayOut: String?
  }
  private let id = UUID()
  private let files: LockFiles
  private let alone: (() -> Void) -> Void
  private let calendar: Calendar
  private let clock: (Date) -> Date
  /// It asks nobody: apps are to be opened for good, or others came in between again and again.
  private let isAlone: Bool
  /// iPhone may be slow each time, and then going by an older clock is better than never being done.
  private let isPatient: Bool

  private(set) var read = LockRead.nowhere
  private(set) var wasCutOff = false
  /// Everything was deleted, and this look is there for one that may still shut an app.
  private(set) var isAfterDeletion = false
  /// Another look was there at some time during this one, or there may have been one.
  private(set) var hadOthers = false
  /// When the newest of those began that were there as this one began.
  private(set) var othersThen: Date?
  /// And of those that are still there after this one.
  private(set) var othersSince: Date?
  /// It went by something that's no longer so. From then on it changes nothing, and its result is worth
  /// nothing.
  private(set) var isPassed = false
  /// What was asked is written down, so it's done, whatever comes after.
  private(set) var isWritten = false
  /// There was a book as this look began, whether it could be read or not.
  var hadBook: Bool { stamps.contains { $0 != .none } }
  private var stamps: [Stamp] = []
  private var began = Date.distantPast
  private var end: Date?
  private var isOver = false

  init(
    _ files: LockFiles, in calendar: Calendar, isAlone: Bool, isPatient: Bool,
    clock: @escaping (_ since: Date) -> Date, alone: @escaping (() -> Void) -> Void
  ) {
    (self.files, self.calendar, self.alone, self.clock) = (files, calendar, alone, clock)
    (self.isAlone, self.isPatient) = (isAlone, isPatient)
  }

  // MARK: The files

  /// Leaves a mark and reads the book. `trace` asks iPhone, so it's asked before.
  func start(at now: Date, trace: () -> PhoneLock.Trace) {
    let trace = files.disk.look(at: LockFiles.book) == .nothing ? trace() : .nothing
    isAfterDeletion = trace == .deleted
    alone {
      let now = clock(now)
      let (marks, isUnknown) = marks()
      var others = marks.filter { abs(now.timeIntervalSince($0.since)) < LockNumbers.lookingLasts }
      let waysOut = files.wayOut().map(LockBook.waysOut) ?? []
      others.removeAll { $0.wayOut.map(LockBook.over).map(waysOut.contains) ?? false }
      for name in waysOut
      where !LockBook.isOver(name) && !others.contains(where: { $0.wayOut == name }) {
        others.append(Mark(id: UUID(), since: now, wayOut: name))
      }
      wasCutOff =
        isUnknown
        || marks.contains {
          $0.wayOut == nil && abs(now.timeIntervalSince($0.since)) > LockNumbers.lookLasts
        }
      othersThen = others.map(\.since).max()
      hadOthers = !write(others + [Mark(id: id, since: now)]) || !others.isEmpty
      stamps = stampsNow()
      read = files.read(wasHere: { trace == .here })
    }
  }
  /// The time this look goes by. It's read after the book, never before.
  func begins(at now: Date) { goes(by: read.known, from: now) }

  func write(_ body: () -> Bool) -> Bool {
    var isDone = false
    alone {
      let isSame = stampsNow() == stamps
      if !isSame { hadOthers = true }
      guard !isPassed, isAlone || isSame else {
        isPassed = true
        return
      }
      isDone = body()
      stamps = stampsNow()
    }
    return isDone
  }
  func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    let isDone = write { files.write(book, spare: spare, beside: beside) }
    if isDone {
      isWritten = true
      goes(by: book, from: began)
    }
    return isDone
  }

  func isOver(at now: Date) {
    guard !isOver else { return }
    isOver = true
    alone {
      let (marks, _) = marks()
      let others = marks.filter {
        $0.id != id && abs(clock(now).timeIntervalSince($0.since)) < LockNumbers.lookingLasts
      }
      if marks.count == others.count { hadOthers = true }
      // Its last call may have come after theirs, with the apps or the hours from before.
      if stampsNow() != stamps { (hadOthers, isPassed) = (true, true) }
      othersSince = others.map(\.since).max()
      _ = write(others)
    }
  }

  private func stampsNow() -> [Stamp] {
    [LockFiles.book, LockFiles.beside].map(files.disk.stamp)
  }
  private func marks() -> ([Mark], isUnknown: Bool) { Self.marks(in: files) }
  private func write(_ marks: [Mark]) -> Bool { Self.write(marks, in: files) }
  private static func marks(in files: LockFiles) -> ([Mark], isUnknown: Bool) {
    switch files.disk.look(at: LockFiles.looking) {
    case .nothing: return ([], false)
    case .shut: return ([], true)
    case .data(let data):
      let marks = try? JSONDecoder().decode([Mark].self, from: data)
      return (marks ?? [], marks == nil)
    }
  }
  private static func write(_ marks: [Mark], in files: LockFiles) -> Bool {
    if marks.isEmpty {
      files.disk.remove(LockFiles.looking)
      return true
    }
    return (try? JSONEncoder().encode(marks)).map { files.disk.put($0, at: LockFiles.looking) }
      ?? false
  }
  /// That way out is over. Whoever calls this has the files to itself.
  static func forget(_ wayOut: String, in files: LockFiles) {
    let (marks, _) = marks(in: files)
    let others = marks.filter { $0.wayOut != wayOut }
    if others.count < marks.count { _ = write(others, in: files) }
  }

  // MARK: Before a call to iPhone

  func isStillSo() -> Bool {
    if isPassed { return false }
    if isAlone { return true }
    let now = clock(began)
    let isLate = isPatient && abs(now.timeIntervalSince(began)) > LockNumbers.lookLasts
    isPassed = isLate || end.map { $0 <= now } ?? false || stampsNow() != stamps
    return !isPassed
  }
  private func goes(by book: LockBook?, from now: Date) {
    began = now
    end = book?.holds(from: now, in: calendar)
  }

  // MARK: After the last one

  enum Left { case right, wrong, deleted }
  /// How the phone was left, by the newest book.
  func left(_ phone: PhoneLock) -> Left {
    guard hadOthers || phone.isOpenedSince || isAfterDeletion else { return .right }
    func isRight(_ book: LockBook) -> Bool {
      // Somebody was let out, and neither the disk nor iPhone has taken that yet. Another look would shut
      // them in again.
      book.isCarriedOut(
        isShut: phone.isShut() || phone.isOpenedHere && !book.shut.isEmpty, phone.runningTimers(),
        ways: phone.waysOut(), at: clock(began), in: calendar)
    }
    switch files.read(keeps: false, wasHere: { false }) {
    case .book(let book, _): return isRight(book) ? .right : .wrong
    case .newer(let theirs, let mine): return isRight(theirs.with(mine)) ? .right : .wrong
    case .none(_, hadOne: false):
      let timers = phone.runningTimers()
      if phone.isShut() || timers.contains(where: { LockBook.isTimer($0) && !LockBook.isRetry($0) })
      {
        return .deleted
      }
      if othersSince == nil, timers.contains(where: LockBook.isRetry) {
        LockRun(phone, in: calendar).stopLookingAgain()
      }
      return .right
    case .none, .unreadable, .nowhere, .earlier: return .right
    }
  }
}

extension LookTurn {
  /// Looks until one look was right all the way. `make` makes the phone as it is now, `now` is the time it
  /// says, and `body` is one look at it. What was asked is done once: after that it's only looked at.
  static func take(
    _ command: LockCommand?, _ wake: LockWake, alone: @escaping (() -> Void) -> Void,
    _ make: () -> PhoneLock?, now: (PhoneLock) -> Date,
    _ body: (PhoneLock, Date, LockWake, LockCommand?) -> LockResult?
  ) -> LockResult? {
    var (command, wake) = (command, wake)
    var (done, answer): (LockResult?, LockAnswer?)
    var (hadBook, wrong) = (false, 0)
    // What somebody asked for is done whatever is there. After that it's only for what an earlier look left, so it
    // ends where a book is there again: they've set the lock up anew.
    var isAgain = false
    for left in (0..<LockNumbers.looks).reversed() {
      guard let first = make() else { return nil }
      guard let files = first.files else { return body(first, now(first), wake, command) }
      let isDeletion = command == .deleteEverything
      let turn = LookTurn(
        files, in: first.calendar, isAlone: isDeletion ? !isAgain : left == 0,
        isPatient: left >= LockNumbers.looks / 2, clock: { first.clock(since: $0) }, alone: alone)
      turn.start(at: now(first), trace: first.trace)
      if isDeletion, isAgain, turn.hadBook { (command, wake) = (nil, .tap) }
      guard var phone = make() else { return nil }
      phone.turn = turn
      let time = now(phone)
      turn.begins(at: time)
      let result = body(phone, time, wake, command)
      if turn.isPassed, !turn.isWritten { continue }
      answer = answer ?? result?.answer
      done = result
      done?.answer = answer.map { $0.with(result?.status) }
      if !isDeletion { (command, wake) = (nil, .tap) }
      hadBook = hadBook || turn.read.known != nil
      let state = turn.isPassed ? .wrong : turn.left(first)
      if let began = turn.othersSince {
        LockRun(first, in: first.calendar)
          .lookAfterOthers(since: began, at: first.clock(since: time))
      }
      // Something iPhone doesn't do is no better for being asked again and again.
      if state == .right || wrong == 2 { break }
      if !turn.isPassed { wrong += 1 }
      // What was going on when everything was deleted goes too.
      if state == .deleted, hadBook || isDeletion || turn.isAfterDeletion {
        (command, isAgain) = (.deleteEverything, true)
      }
    }
    return done
  }
}

extension LockAnswer {
  /// The same answer, with how it is by now.
  fileprivate func with(_ newer: LockStatus?) -> LockAnswer {
    guard var status = newer else { return self }
    status.next = status.next ?? self.status.next
    return switch self {
    case .done: .done(status)
    case .fromMorning: .fromMorning(status)
    case .refused(let refusal, _): .refused(refusal, status)
    }
  }
}
