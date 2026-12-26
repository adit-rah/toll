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
  private let file: URL?
  private let disk: any Disk
  private let redraw: @MainActor () -> Void
  private var written: (day: WidgetDay, at: Date)?
  /// What the lock last said, to tell a change from another reading of the same.
  private var lock: (state: LockState, span: Span?, apps: Int)?

  /// How long what's written is left alone when nothing in it has changed.
  private static let fresh: TimeInterval = 60

  public init(_ context: PartContext) {
    // Typed where it's written, so the list of saved files can be checked against it.
    file = context.kept?.appendingPathComponent("widget-day.json")
    disk = context.disk
    redraw = context.redraw
    if let file, case .data(let data) = context.disk.look(at: file),
      let day = try? JSONDecoder().decode(WidgetDay.self, from: data)
    {
      written = (day, .distantPast)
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
        remove()
        written = nil
      } else {
        let day = WidgetDay(
          plan, at: now, calendar: snapshot.calendar, usual: snapshot.usual,
          window: snapshot.window, sky: snapshot.sky,
          wentOutside: snapshot.facts.value(Self.beenOutside, at: now) == true
            ? snapshot.night : nil,
          friendMayLock: FriendPages.friendMayLock(snapshot))
        let isThere = disk.look(at: file) != .nothing
        dayMoved = written.map { !$0.day.shows(sameAs: day) } ?? true
        let isOld = written.map { now.timeIntervalSince($0.at) >= Self.fresh } ?? true
        if dayMoved || isOld || !isThere { write(day, to: file, at: now) }
      }
    }
    if dayMoved || lockMoved { redraw() }
  }

  public func forget() async {
    remove()
    written = nil
    lock = nil
    redraw()
  }

  private static let beenOutside = FactKey<Bool>("outside.today")

  private func write(_ day: WidgetDay, to file: URL, at now: Date) {
    let saved = Saved.widgetDay
    guard let data = try? JSONEncoder().encode(day),
      (try? disk.put(data, at: file, opens: saved.opens, inBackup: saved.isInBackup)) != nil
    else {
      // What's there is from before the change.
      remove()
      return
    }
    written = (day, now)
  }

  private func remove() {
    if let file { try? disk.remove(file) }
  }
}
