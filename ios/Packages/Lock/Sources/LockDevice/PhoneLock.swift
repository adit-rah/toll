import Foundation
import LockRules
import Promises

/// What the lock asks of a phone, done with Apple's calls and the lock's files. It decides nothing.
public struct PhoneLock: LockPhone {
  /// What only the program that's asking can know.
  public struct Known: Sendable {
    /// iPhone's word for which phone this is.
    public var phone: String?
    /// The places it can say something about now.
    public var places: [UUID: Bool] = [:]
    /// Seconds nobody can change by setting the clock.
    public var ticks: Ticks?
    /// What the clock said at that very moment.
    var date: Date?
    /// iPhone's answer about Screen Time access. Nil in an extension: asking there loads too much, and
    /// the answer is often wrong. It goes by what the app was last told.
    public var access: Access?
    /// A page is waiting. Screen Time isn't asked: this program's last look says how the phone was left.
    var isForPage = false
    /// The button on a locked app that brought it here.
    var tapped: Tapped?
    public init() {}
  }

  static let shield = "lock"
  static func shield(_ index: Int) -> String { index == 0 ? shield : "\(shield).\(index)" }
  /// All that may hold apps shut, for whoever opens everything or asks whether anything is. This lock's come first:
  /// each one before them is a call someone waits for.
  static let everyShield = (0..<LockNumbers.shields).map(shield) + OldNames.shields

  let screenTime: any ScreenTime
  /// Nil when iPhone doesn't give the folder the app and its extensions share.
  let files: LockFiles?
  let calendar: Calendar
  let known: Known
  let clock: (() -> Date)?
  /// This look beside others. Nil for whoever changes nothing, or knows that nobody else is there.
  var turn: LookTurn?
  /// How often the app had opened everything without the lock by then.
  private let opened: Int?
  /// The way out this look knows of.
  final class Out {
    var name: String?
  }
  private let out: Out
  /// What a page goes by. Nil for whoever asks Screen Time itself.
  private var page: LastBook? { known.isForPage ? files?.last : nil }

  public init(
    _ screenTime: any ScreenTime, _ disk: (any LockDisk)?, in calendar: Calendar, _ known: Known,
    clock: (() -> Date)? = nil
  ) {
    self.init(screenTime, disk, in: calendar, known, lastBook: nil, clock: clock)
  }
  init(
    _ screenTime: any ScreenTime, _ disk: (any LockDisk)?, in calendar: Calendar, _ known: Known,
    lastBook: LastBook?, clock: (() -> Date)? = nil, out: Out = Out()
  ) {
    self.out = out
    self.clock = clock
    opened = lastBook?.used.times
    self.screenTime = screenTime
    files = disk.map { LockFiles(disk: $0, last: lastBook) }
    self.calendar = calendar
    self.known = known
  }

  public func clock(since began: Date) -> Date { clock?() ?? began }
  /// When this was made, or `other` where nobody says.
  func made(or other: Date) -> Date { known.date ?? clock(since: other) }

  // MARK: Files

  public func began(_ wake: LockWake, at now: Date) -> Bool {
    if let turn { return turn.wasCutOff }
    guard let files else { return false }
    let wasCutOff = files.disk.look(at: LockFiles.looking) != .nothing
    _ = files.disk.put(Data("\(wake)".utf8), at: LockFiles.looking)
    return wasCutOff
  }
  public func ended() {
    if let turn { return turn.isOver(at: known.date ?? .distantPast) }
    files?.disk.remove(LockFiles.looking)
  }
  /// Writes a file beside the book, unless another look knows better by now.
  @discardableResult private func beside(_ write: () -> Bool) -> Bool {
    turn?.write(write) ?? write()
  }
  /// Nothing is asked of iPhone for a look that's been passed.
  private var mayAct: Bool { turn?.isStillSo() ?? true }

  public func read() -> LockRead { turn?.read ?? files?.read(wasHere: wasHere) ?? .nowhere }
  public func peek() -> LockRead { files?.read(keeps: false, wasHere: wasHere) ?? .nowhere }
  func wasHere() -> Bool { trace() == .here }

  /// What iPhone says about a lock that has no book.
  enum Trace { case nothing, here, deleted }
  /// A lock that's on has more timers than the one that only has it looked at. Where that's the only one,
  /// everything was deleted beside a look that wasn't over. What's shut then was shut by that one, and nobody
  /// wants it.
  func trace() -> Trace {
    let timers = (page?.timersWithoutBook ?? runningTimers()).filter(LockBook.isTimer)
    if timers.contains(where: { !LockBook.isRetry($0) }) { return .here }
    if !timers.isEmpty { return .deleted }
    return isShut() ? .here : .nothing
  }
  public func write(_ book: LockBook, spare: LockSpare, beside: Bool) -> Bool {
    turn?.write(book, spare: spare, beside: beside)
      ?? files?.write(book, spare: spare, beside: beside) ?? false
  }
  public func write(_ spare: LockSpare) {
    beside {
      files?.write(spare)
      return true
    }
  }
  public func wayOutBeside() -> String? { files?.spare()?.wayOut }
  public func bareWayOut() -> String? {
    out.name = files?.wayOut()
    return out.name
  }
  public func tookBareWayOut() {
    if let name = out.name, files?.wayOut() == name { files?.disk.remove(LockFiles.out) }
  }
  /// Someone used the bare way out since this look began. Its timer may still be waiting for iPhone, and then
  /// nothing else says so. The count is there without the file too, but only in the app.
  var isOpenedSince: Bool {
    isOpenedHere || files.map { $0.wayOut() != out.name } ?? false
  }
  /// The app itself knows of it.
  var isOpenedHere: Bool { files?.last?.used.times != opened }
  public func forget() -> Bool { beside { files?.forget() ?? false } }
  public func setAside() -> String? {
    var place: String?
    beside {
      place = files?.setAside()
      return place != nil
    }
    return place
  }
  public func putBack(_ aside: String) {
    beside {
      files?.putBack(aside)
      return true
    }
  }
  public func asides() -> Set<Int> { files?.asides() ?? [] }
  public func removeAside(_ number: Int) { files?.disk.remove(LockFiles.aside(number)) }
  public func removeAnswer() { files?.disk.remove(LockFiles.answer) }
  public func leave(_ answer: WidgetAnswer) {
    beside {
      files?.leave(answer)
      return true
    }
  }

  public func othersSince() -> Date? { turn?.othersThen }

  // MARK: Timers

  /// Without the phone test's, which would be stopped as one nobody knows.
  public func runningTimers() -> [String] {
    screenTime.timers().filter { !$0.hasPrefix("phonetest.") }
  }
  public func runningTimers(for book: LockBook) -> [String] {
    page?.timers(for: book) ?? runningTimers()
  }
  public func start(_ timer: LockTimer) -> Bool {
    mayAct && screenTime.start(timer.name, TimerHours(timer, in: calendar))
  }
  public func stop(_ names: [String]) { if mayAct { screenTime.stop(names) } }

  // MARK: Apps

  /// The new ones first, so an app that was in another place in the list is never open in between.
  public func set(_ apps: [AppChoice]) { set(apps, among: LockNumbers.shields) }
  public func set(_ apps: [AppChoice], among count: Int) {
    for (index, apps) in apps.enumerated() where mayAct && !isOpenedSince {
      screenTime.shut(Self.shield(index), apps)
      // It took its time, and they were let out meanwhile.
      if isOpenedSince { screenTime.open(Self.shield(index)) }
    }
    open(apps.count..<max(apps.count, count))
  }
  public func openStrays(from count: Int) { open(count..<max(count, LockNumbers.shields)) }
  private func open(_ shields: Range<Int>) {
    for index in shields where mayAct { screenTime.open(Self.shield(index)) }
  }
  public func isShut() -> Bool {
    page?.isShutWithoutBook ?? isShut(among: LockNumbers.shields)
  }
  public func isShut(among count: Int, for book: LockBook) -> Bool {
    page?.isShut(for: book) ?? isShut(among: count)
  }
  private func isShut(among count: Int) -> Bool {
    (0..<count).contains { screenTime.isShut(Self.shield($0)) }
  }
  public func isOldShut() -> Bool { OldNames.shields.contains { screenTime.isShut($0) } }
  @discardableResult
  public func liftOld() -> Bool {
    let wasShut = isOldShut()
    for name in OldNames.shields where mayAct { screenTime.open(name) }
    return wasShut
  }

  public func reading(for book: LockBook) -> LockReading {
    let gone = book.daytimeChoices.filter { !screenTime.canRead($0.apps) }.map(\.id)
    return LockReading(
      access: known.access ?? book.lastAccess,
      appsReadable: screenTime.canRead(book.nightChoice), daytimeAppsGone: Set(gone),
      choicesAreVoid: known.access == .off,
      places: known.places, ticks: known.ticks, phone: known.phone, tapped: known.tapped)
  }
}
