import Foundation
import Pages
import Promises
import Words

extension PageID {
  /// Choosing when free time is, from its line in the plan.
  public static let freeTime = PageID("free-time")
  /// A bit more of tonight's, from Tonight.
  public static let addFreeTime = PageID("add-free-time")
  /// The morning after.
  public static let freeTimeSpent = PageID("free-time-spent")
}

public enum FreeTimeFlow: Feature {
  public static let pages: [PageID] = [.freeTime, .addFreeTime, .freeTimeSpent]

  public struct State: Sendable, Equatable {
    /// How long before the lock it starts and ends, once they've moved it. Counted from the lock, so
    /// midnight means nothing here.
    var starts: Int?
    var ends: Int?
    var answer: Answer?
    /// Kept so the answer can be changed once it's no longer waiting to be asked.
    var askedAbout: DateInterval?
  }

  /// Free time starts in the five hours before the lock.
  static let furthest = 300
  static let step = 5
  static let shortest = 10
  static let choices = [10, 20, 30]

  static let words = FreeTimeWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if id == .freeTimeSpent, !now.lock.isNight { return spent(state, now) }
    // Once apps are locked there's no free time left to set.
    if now.lock.isNight {
      return Page(id, .list, wayOut: .close, title: words.cannotRunPast)
    }
    guard let lock = anchor(id, now) else {
      return Page(
        id, .view, wayOut: .close, title: words.chooseLockFirst,
        others: id == .addFreeTime ? end(now) : [])
    }
    return id == .addFreeTime ? add(now, lock: lock) : choose(state, now, lock: lock)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    // Left alone at night a page only fades, and nothing changes.
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    if page == .freeTimeSpent {
      guard !now.lock.isNight, case .tap(let id) = input else { return [] }
      return spentTap(id, &state, now)
    }
    // Ending it needs no lock to count from.
    if input == .tap("end"), page == .addFreeTime, !now.lock.isNight, isRunning(now) {
      return [.send(.evening(.endFreeTime)), .close]
    }
    guard !now.lock.isNight, let lock = anchor(page, now) else { return [] }
    let (starts, ends) = times(state, now, lock: lock)
    switch input {
    // Later is nearer the lock. Neither moves the other.
    case .step("starts", let way):
      state.starts = min(max(starts - way * step, ends + shortest), furthest)
    case .step("ends", let way): state.ends = min(max(ends - way * step, 0), starts - shortest)
    case .tap("save"):
      let time = TimeOfDay(of: lock, in: now.calendar)
      return [
        .send(.plan(.setLine(.freeTime, time.adding(-starts), ends: time.adding(-ends)))), .close,
      ]
    case .choose("add", let id):
      guard page == .addFreeTime, let minutes = Int(id), offered(now, lock: lock).contains(minutes)
      else { return [] }
      return [.send(.evening(.addFreeTime(minutes: minutes))), .close]
    default: break
    }
    return []
  }

  // MARK: - Pages

  private static func choose(_ state: State, _ now: Snapshot, lock: Date) -> Page {
    let (starts, ends) = times(state, now, lock: lock)
    func at(_ before: Int) -> Date { lock.addingTimeInterval(Double(-before) * 60) }
    func clock(_ date: Date) -> String { Format.time(date, in: now.calendar) }
    let comes = self.lock(now) != nil
    let to = lock.addingTimeInterval(50 * 60)
    // Five hours of the evening, and further back only for a start that was moved there.
    let from = min(to.addingTimeInterval(Double(-furthest) * 60), at(starts))
    let bar = TimeBar(
      from: from, to: to, piece: DateInterval(start: at(starts), end: at(ends)),
      label: words.free, lock: comes ? lock : nil,
      marks: [from, to].map { Phrase(Format.time($0, in: now.calendar, .short)) })
    let (startsLess, startsMore) = (starts < furthest, starts > ends + shortest)
    let (endsLess, endsMore) = (ends < starts - shortest, ends > 0)
    let steppers = [
      Stepper(
        "starts", words.starts, Phrase(clock(at(starts))), less: words.startEarlier,
        more: words.startLater, canLess: startsLess, canMore: startsMore,
        why: shared.limit(canLess: startsLess, canMore: startsMore)),
      Stepper(
        "ends", words.ends, Phrase(clock(at(ends))), less: words.endEarlier, more: words.endLater,
        canLess: endsLess, canMore: endsMore,
        why: shared.limit(canLess: endsLess, canMore: endsMore)),
    ]
    return Page(
      .freeTime, .view, wayOut: .close, title: words.whenDoYouWantIt,
      parts: [
        .timeBar(bar)
      ] + steppers.map { .steppers([$0]) }
        + (comes ? [.words(words.locks(clock(lock), minutesAfter: ends))] : [])
        + [.note(words.cannotBlock)],
      main: PageButton("save", shared.save, .main))
  }

  private static func add(_ now: Snapshot, lock: Date) -> Page {
    let clock = { (date: Date) in Format.time(date, in: now.calendar) }
    let rows = offered(now, lock: lock).compactMap { minutes in
      now.freeTime.map { free in
        Choice(
          "\(minutes)", words.minutes(minutes),
          detail: words.until(clock(free.end.addingTimeInterval(Double(minutes) * 60))))
      }
    }
    return Page(
      .addFreeTime, .view, wayOut: .close, title: words.addFreeTime,
      lead: words.stillLock(clock(lock)),
      parts: rows.isEmpty
        ? [.words(words.cannotRunPast)]
        : [.choices(id: "add", rows, chosen: [], many: false)],
      others: end(now))
  }

  private static func isRunning(_ now: Snapshot) -> Bool {
    now.freeTime.map { $0.start <= now.now && now.now < $0.end } ?? false
  }

  /// There whenever free time is on, also when nothing can be added to it.
  private static func end(_ now: Snapshot) -> [PageButton] {
    isRunning(now) ? [PageButton("end", words.endFreeTime, .quiet)] : []
  }

  // MARK: - What's known

  /// What the times are counted from. The plan's own lock time does, also while no lock is coming: its
  /// line can still be changed then. Adding to tonight's needs a lock that comes.
  private static func anchor(_ page: PageID, _ now: Snapshot) -> Date? {
    page == .addFreeTime ? lock(now) : planned(now)
  }

  private static func planned(_ now: Snapshot) -> Date? {
    now.tonight?.lines.first { $0.line.kind == .lock }?.at
  }

  /// Tonight's lock, as the plan has it.
  static func lock(_ now: Snapshot) -> Date? {
    // A plan may hold a time that no lock is going to keep.
    switch now.lock.state {
    case .notSetUp, .broken, .away, .skipped, .paused: return nil
    default: return planned(now)
    }
  }

  /// Only what ends by the lock, and only while there's free time to add to.
  static func offered(_ now: Snapshot, lock: Date) -> [Int] {
    guard let free = now.freeTime, free.start <= now.now, now.now < free.end else { return [] }
    return choices.filter { free.end.addingTimeInterval(Double($0) * 60) <= lock }
  }

  /// Minutes before the lock: as moved here, or as the plan has it, or an hour that ends 40 minutes
  /// before.
  static func times(_ state: State, _ now: Snapshot, lock: Date) -> (starts: Int, ends: Int) {
    let line = now.tonight?.lines.first { $0.line.kind == .freeTime }
    func before(_ date: Date?) -> Int? { date.map { Int(lock.timeIntervalSince($0) / 60) } }
    let ends = min(max(state.ends ?? before(line?.ends) ?? 40, 0), furthest - shortest)
    let starts = min(max(state.starts ?? before(line?.at) ?? 100, ends + shortest), furthest)
    return (starts, ends)
  }
}

extension TimeOfDay {
  fileprivate init(of date: Date, in calendar: Calendar) {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    self.init(parts.hour ?? 0, parts.minute ?? 0)
  }
}
