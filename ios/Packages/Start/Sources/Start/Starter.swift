import EarlierFiles
import Foundation
import Promises

/// Starts the app's parts, in order. Whatever fails, the app opens and says which part is off.
///
/// Every step can be done again, so one that was cut off is finished at the next launch.
public actor Starter {
  private let phone: any StartingPhone
  private var running: Task<Started, Never>?
  private var finished: Started?

  public init(_ phone: any StartingPhone) { self.phone = phone }

  /// For every launch and every return to the front. Asked twice at once, it runs once.
  public func start(at now: Date, in calendar: Calendar) async -> Started {
    if let finished {
      // What every return to the front does, whether or not the app has just started.
      await finished.realLock?.look(at: now)
      await finished.plan?.settle(at: now)
      return finished
    }
    if let running { return await running.value }
    let task = Task { [phone] in await Self.run(phone, at: now, in: calendar) }
    running = task
    let started = await task.value
    running = nil
    if !started.isWorthAnotherTry { finished = started }
    return started
  }

  private static func run(_ phone: any StartingPhone, at now: Date, in calendar: Calendar) async
    -> Started
  {
    var app = Started()
    let isCovered = await phone.prepareFolders()
    if !isCovered { app.off.insert(.folders) }

    // Before anything else is read or written.
    if let erased = await phone.finishDeletion(at: now) {
      app.stays = erased.stays
      if !erased.isDone { app.off.insert(.deletion) }
      if !erased.canStartAgain {
        app.maySetUp = false
        app.off.formUnion([.lock, .plan, .messages, .friends])
        return app
      }
    }

    var keeps = false
    if let seat = await phone.lock() {
      app.lock = seat.part
      if case .real(let lock) = seat {
        keeps = true
        await handOver(to: lock, phone, &app, at: now, in: calendar)
        if app.lock != nil { app.realLock = lock }
      }
    } else {
      app.off.insert(.lock)
    }

    // The plan keeps a health answer, so it needs the covered folder.
    if isCovered, let lock = app.lock { app.plan = await phone.plan(lock: lock, keeps: keeps) }
    await app.plan?.settle(at: now)
    if let plan = app.plan { app.messages = await phone.messages(plan: plan, keeps: keeps) }
    app.friends = await phone.friends()

    if app.plan == nil { app.off.insert(.plan) }
    if app.messages == nil { app.off.insert(.messages) }
    if app.friends == nil { app.off.insert(.friends) }
    return app
  }

  /// Once: the lock stops being new as soon as it has saved what it was given.
  private static func handOver(
    to lock: any StartingLock, _ phone: any StartingPhone, _ app: inout Started, at now: Date,
    in calendar: Calendar
  ) async {
    if lock.isFirstTime {
      let brought: HandOver?
      switch await phone.readEarlier(in: calendar) {
      case .shut:
        // Apps may be locked: nothing is changed, and it's asked again.
        app.off.formUnion([.handOver, .lock])
        app.lock = nil
        return
      case .app(let earlier, let wasEnded):
        brought =
          earlier.isSetUp ? earlier.handOver(at: now, in: calendar, wasEnded: wasEnded) : nil
      case .lost:
        app.off.insert(.handOver)
        brought = nil
      case .nothing:
        brought = nil
      }
      await phone.stopEarlierPlaces()
      await lock.begin(with: brought, at: now)
      guard !lock.isFirstTime else {
        app.off.formUnion([.handOver, .lock])
        app.lock = nil
        return
      }
    }
    await phone.clearEarlier()
    await lock.look(at: now)
  }
}
