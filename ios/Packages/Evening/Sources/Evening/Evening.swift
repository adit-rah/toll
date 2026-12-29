import Foundation
import Promises
import SavedFiles

/// Keeps free time and tomorrow's tasks. One program writes it, the app.
public struct Evening: Sendable {
  private let store: any Storing<EveningKept>
  private let reminders: any Reminders

  public init?(
    _ saved: Saved, in folder: URL, reminders: any Reminders, files: any Filing = PlainFiles()
  ) {
    guard let store = files.open(saved, in: folder, format: Format<EveningKept>()) else {
      return nil
    }
    self.store = store
    self.reminders = reminders
  }

  /// Past any morning, and over before the next one. Not a date: someone may wake before midnight.
  private static let outsideCounts: TimeInterval = 12 * 3600

  /// What can't be read shows as nothing, and is never written over.
  private var kept: EveningKept { store.read().value ?? EveningKept() }

  /// Fills in what this part knows.
  public func fill(_ now: inout Snapshot) {
    note(now)
    let kept = kept
    now.freeTime = FreeTime.tonight(now, kept)
    now.lastFreeTime = FreeTime.toAskAbout(now, kept)
    now.asksAboutFreeTime = !kept.neverAsk
    now.tasks = Tasks.current(kept.tasks, now)
    if let outside = kept.outside {
      now.facts[FactKey<Bool>("outside.today")] = Fact(
        true, source: .told, asOf: outside,
        ends: outside.addingTimeInterval(Self.outsideCounts))
    }
    let minutes = kept.minutes(by: now.now)
    now.facts[.freeMinutes] =
      minutes.isEmpty ? nil : Fact(minutes, source: .told, asOf: now.now)
    now.facts[.freeTimeWas] =
      kept.spent.isEmpty ? nil : Fact(kept.spent.map(\.well), source: .told, asOf: now.now)
  }

  /// Nothing tells the app that free time ended, so it's written down as the app is looked at. A
  /// file that can't be read is left alone.
  private func note(_ now: Snapshot) {
    let read = store.read()
    var seen = read.value ?? EveningKept()
    seen.note(now)
    guard seen != (read.value ?? EveningKept()) else { return }
    _ = store.change { kept in
      var value = kept ?? EveningKept()
      value.note(now)
      kept = value
    }
  }

  /// "Delete everything": the reminders made for tasks hold their words, so they go too.
  public func removeReminders() async {
    for id in kept.reminders.values { await reminders.remove(id) }
  }

  /// The minutes that may be added to free time now.
  public func offered(_ now: Snapshot) -> [Int] { FreeTime.offered(now, kept) }

  /// False when nothing was written: the command isn't this part's, or doesn't hold now.
  @discardableResult
  public func carryOut(_ command: EveningCommand, _ now: Snapshot) async -> Bool {
    // Nobody could say later which reminder is this one's, so it isn't set and they're told.
    if case .remind = command, store.isUnseen { return false }
    let before = kept
    var done = change(command, now)
    switch command {
    // The reminder follows the task: a new time or new words replace it, and deleting removes it.
    case .remind(let id, _), .saveTask(let id, _), .deleteTask(let id):
      if done { await remind(id, was: before.reminders[id], now) }
    case .tick(let id, true):
      if done { await remind(id, was: before.reminders[id], now) }
    default: break
    }
    return done
  }

  private func change(_ command: EveningCommand, _ now: Snapshot) -> Bool {
    var (done, isAsked) = (false, false)
    var wrote = store.change { kept in
      isAsked = true
      var value = kept ?? EveningKept()
      done = value.apply(command, now)
      if done { kept = value }
    }
    if !isAsked, store.isUnseen {
      // Only what's said now. It goes on top of the rest as soon as that can be opened.
      var value = EveningKept()
      done = value.apply(command, now)
      if done { wrote = store.write(value) }
    }
    return done && (wrote == .saved || store.triesAgain)
  }

  private func remind(_ id: UUID, was: String?, _ now: Snapshot) async {
    if let was { await reminders.remove(was) }
    var made: String?
    if let task = kept.tasks.first(where: { $0.id == id }), !task.done,
      let date = Tasks.reminderDate(task, now.calendar), date > now.now
    {
      made = await reminders.add(task.text, at: date)
    }
    _ = store.change { kept in kept?.reminders[id] = made }
  }
}

extension EveningKept {
  private static let weeksKept = 21

  mutating func apply(_ command: EveningCommand, _ now: Snapshot) -> Bool {
    // Yesterday's are gone before anything is done with today's.
    tasks = Tasks.current(tasks, now)
    reminders = reminders.filter { id, _ in tasks.contains { $0.id == id } || id == command.task }
    switch command {
    case .addFreeTime(let minutes):
      guard FreeTime.offered(now, self).contains(minutes) else { return false }
      change(now.night) { $0.added += minutes }
    case .endFreeTime:
      guard let free = FreeTime.tonight(now, self), now.now < free.end else { return false }
      change(now.night) { $0.ended = now.now }
    // A second answer for the same morning is a change of mind, and replaces the first.
    case .freeTimeWas(let well):
      answered = now.night
      neverAsk = false
      spent.removeAll { $0.night == now.night }
      spent = spent.suffix(Self.weeksKept - 1) + [.init(night: now.night, well: well)]
    case .stopAskingAboutFreeTime: neverAsk = true
    case .askAboutFreeTime(let asks): neverAsk = !asks
    case .forgetFreeTime: (spent, evenings) = ([], [])
    case .saveTask(let id, let text):
      return Tasks.save(id, text, in: &tasks, night: now.night)
    case .tick(let id, let done): return Tasks.change(id, in: &tasks) { $0.done = done }
    case .keepForTomorrow(let id):
      return Tasks.change(id, in: &tasks) { $0.night = now.night }
    case .remind(let id, let time): return Tasks.change(id, in: &tasks) { $0.time = time }
    case .deleteTask(let id):
      guard tasks.contains(where: { $0.id == id }) else { return false }
      tasks.removeAll { $0.id == id }
    case .iWentOutside: outside = now.now
    // The usual times are the plan's, set with `.plan(.setLine)`. Naps are the alarm's.
    default: return false
    }
    return true
  }

  private mutating func change(_ night: Night, _ edit: (inout FreeChange) -> Void) {
    var change =
      tonight?.night == night ? tonight ?? FreeChange(night: night) : FreeChange(night: night)
    edit(&change)
    tonight = change
  }
}

extension EveningCommand {
  /// The task this is about, if it's about one.
  fileprivate var task: UUID? {
    switch self {
    case .saveTask(let id, _), .tick(let id, _), .keepForTomorrow(let id), .deleteTask(let id),
      .remind(let id, _):
      id
    default: nil
    }
  }
}
