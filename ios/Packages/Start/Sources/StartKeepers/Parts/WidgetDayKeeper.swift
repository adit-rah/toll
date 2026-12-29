import Foundation
import FriendsPages
import Promises
import SavedFiles
import Start

/// Writes what the Home Screen widget is told of the plan: each time the app has been away a moment,
/// changed or not, and whenever it would read differently. Whether apps are locked is the lock's own
/// to say, in its own file, and the widget believes that first.
public final class WidgetDayKeeper: MadePart, WatchingPart {
  public var changed: () -> Void = {}
  /// Nil when there's nowhere to keep it. It goes through the app's one door, so that "Delete
  /// everything" shuts it too.
  private let file: (any Storing<WidgetDay>)?
  private var isThere = false
  private let redraw: @MainActor () -> Void
  private var written: (day: WidgetDay, at: Date)?
  /// What's done with the file, one thing after another. Whoever tapped waits for none of it.
  private var work: Task<Void, Never>?
  /// What the lock last said, to tell a change from another reading of the same.
  private var lock: (state: LockState, span: Span?, apps: Int)?

  /// How long what's written is left alone when nothing in it has changed.
  private static let fresh: TimeInterval = 60

  public init(_ context: PartContext) {
    file = context.kept.flatMap {
      context.files.open(.widgetDay, in: $0, format: Format<WidgetDay>())
    }
    redraw = context.redraw
    if let day = file?.read().value {
      written = (day, .distantPast)
      isThere = true
    }
  }

  public func fill(_ snapshot: inout Snapshot) {}

  /// The old day goes before a change to it, so that dying half way leaves none, never an old one.
  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    switch command {
    case .plan, .lock: remove()
    default: break
    }
    return nil
  }

  public func look(_ started: Started, _ snapshot: Snapshot) {
    let status = (snapshot.lock.state, snapshot.lock.span, snapshot.lock.apps)
    let lockMoved = lock.map { $0 != status } ?? false
    lock = status
    var dayMoved = false
    if let file, started.lock != nil, let plan = started.plan, plan.canRead() {
      let now = snapshot.now
      if plan.plan(at: now) == nil {
        dayMoved = written != nil
        if isThere { remove() }
        written = nil
      } else {
        let day = WidgetDay(
          plan, at: now, calendar: snapshot.calendar, usual: snapshot.usual,
          window: snapshot.window, sky: snapshot.sky,
          wentOutside: snapshot.facts.value(Self.beenOutside, at: now) == true
            ? snapshot.night : nil,
          friendMayLock: FriendPages.friendMayLock(snapshot),
          mayGetUp: plan.healthAnswer().mayOfferEarlierNapOrTest
            && !snapshot.situation.contains(.healthCaution),
          slept: snapshot.facts.value(.lastNightMinutes, at: now).map {
            .init(night: snapshot.night, minutes: $0)
          },
          tasksWritten: snapshot.tasks.contains { $0.night == snapshot.night }
            ? snapshot.night : nil,
          test: snapshot.facts.value(Self.testHabit, at: now).map {
            .init(
              on: snapshot.calendar.startOfDay(for: now), habit: $0,
              at: snapshot.facts.value(Self.testAt, at: now))
          })
        dayMoved = written.map { !$0.day.shows(sameAs: day) } ?? true
        let isOld = written.map { now.timeIntervalSince($0.at) >= Self.fresh } ?? true
        if dayMoved || isOld || !isThere { write(day, to: file, at: now) }
      }
    }
    if dayMoved || lockMoved { afterWork { [redraw] in redraw() } }
  }

  public func forget() async {
    remove()
    written = nil
    lock = nil
    await work?.value
    redraw()
  }

  public func settled() async { await work?.value }

  private static let beenOutside = FactKey<Bool>("outside.today")
  private static let testHabit = FactKey<String>("test.habit")
  private static let testAt = FactKey<Date>("test.at")

  private func write(_ day: WidgetDay, to file: any Storing<WidgetDay>, at now: Date) {
    written = (day, now)
    isThere = true
    onFile { [weak self] in
      guard file.write(day) != .saved else { return }
      // What's there is from before the change.
      file.delete()
      Task { @MainActor in self?.isThere = false }
    }
  }

  private func remove() {
    guard let file else { return }
    isThere = false
    onFile { file.delete() }
  }

  /// A disk that hangs holds only this.
  private static let thread = OwnThread("widget's days")
  private func onFile(_ step: @escaping @Sendable () -> Void) {
    work = Task.detached(executorPreference: Self.thread) { [work] in
      await work?.value
      step()
    }
  }
  /// The widget reads the file, so it's drawn again only once that's as it should be.
  private func afterWork(_ step: @escaping @MainActor () -> Void) {
    work = Task { [work] in
      await work?.value
      step()
    }
  }
}
