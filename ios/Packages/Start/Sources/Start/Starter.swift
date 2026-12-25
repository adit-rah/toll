import EarlierFiles
import Foundation
import Promises
import SavedFiles

/// Starts the app's parts, in order. Whatever fails, the app opens and says which part is off.
///
/// It's the only holder of the parts, and it's asked again at every return to the front. A part that
/// started is kept and handed out again, so no two ever write one file, and one that couldn't be is
/// tried again. Every step can be done again, so one that was cut off is finished the next time.
public actor Starter {
  private struct Kept {
    var lock: LockSeat?
    var doored: DooredLock?
    var plan: (any PlanPart)?
    var messages: MessageParts?
    var friends: FriendParts?
  }
  private let phone: any StartingPhone
  private var kept = Kept()
  private var running: Task<Started, Never>?
  private var door = Door()
  private let patience: Duration

  /// A deletion waits `patience` at most for a command that's still at work.
  public init(_ phone: any StartingPhone, patience: Duration = .seconds(3)) {
    self.phone = phone
    self.patience = patience
  }

  /// Asked twice at once, it runs once.
  public func start(at now: Date, in calendar: Calendar) async -> Started {
    if let running { return await running.value }
    return await alone { await $0.run(at: now, in: calendar) }
  }

  /// The one way to delete while the app is open. The parts are let go first, so none of them writes
  /// back what's being erased, and the screens take the new ones.
  public func deleteEverything(at now: Date, in calendar: Calendar) async -> Started {
    while let running { _ = await running.value }
    return await alone {
      await $0.letGo()
      let result = await $0.phone.deleteEverything(at: now)
      return await $0.run(at: now, in: calendar, after: result)
    }
  }

  /// The page that says something was lost has been seen.
  public func sawLost() async { await phone.setLost(false) }

  /// Nothing else starts or deletes until `work` is done.
  private func alone(_ work: @escaping @Sendable (isolated Starter) async -> Started) async
    -> Started
  {
    let task = Task {
      let started = await work(self)
      running = nil
      return started
    }
    running = task
    return await task.value
  }

  /// Nothing new gets in, what's inside comes out, and only then is anything closed to it.
  private func letGo() async {
    await door.shut(waiting: patience)
    door = Door()
    kept = Kept()
    await phone.letGo()
  }

  private func run(at now: Date, in calendar: Calendar, after asked: EraseResult? = nil) async
    -> Started
  {
    var app = Started()
    let isCovered = await phone.prepareFolders()
    if !isCovered { app.off.insert(.folders) }

    // Before anything else is read or written.
    // Nothing could be written down, so nothing was deleted.
    if asked?.began == false { app.couldNotDelete = true }
    let noted = await phone.finishDeletion(at: now)
    if let erased = noted ?? asked.flatMap({ $0.began ? $0 : nil }) {
      app.stays = erased.stays
      if !erased.isDone { app.off.insert(.deletion) }
      if !erased.canStartAgain {
        await letGo()
        app.maySetUp = false
        app.off.formUnion([.lock, .plan, .messages, .friends])
        return app
      }
    }

    var seat = kept.lock
    if seat == nil { seat = await phone.lock() }
    if case .real(let lock) = seat, !(await ready(lock, at: now, in: calendar)) {
      app.off.insert(.handOver)
      seat = nil
    }
    kept.lock = seat
    // Right after its look. A lock that stands in has made its nights up.
    if isCovered, case .real(let lock) = seat {
      await phone.keepNights(of: lock, at: now, in: calendar)
    }
    if let seat, kept.doored == nil {
      kept.doored =
        switch seat {
        case .real(let lock):
          DooredLock(KeepingLock(lock: lock, phone: phone, door: door), door)
        case .standIn(let lock): DooredLock(lock, door)
        }
    }
    app.lock = seat == nil ? nil : kept.doored
    if app.lock == nil { app.off.insert(.lock) }
    if await phone.isLost() { app.off.insert(.handOver) }

    // The plan keeps a health answer, so it needs the covered folder.
    if kept.plan == nil, isCovered, let seat, let lock = app.lock {
      kept.plan = await phone.plan(lock: lock, keeps: seat.isReal).map { DooredPlan($0, door) }
    }
    await kept.plan?.settle(at: now)
    if kept.messages == nil, let plan = kept.plan, let seat,
      let parts = await phone.messages(plan: plan, keeps: seat.isReal)
    {
      kept.messages = MessageParts(
        messages: DooredMessages(parts.messages, door), outbox: DooredOutbox(parts.outbox, door))
    }
    if kept.friends == nil, let parts = await phone.friends() {
      kept.friends = FriendParts(
        friends: DooredFriends(parts.friends, door), letters: DooredLetters(parts.letters, door),
        post: DooredPost(parts.post, door))
    }

    app.plan = kept.plan
    app.messages = kept.messages
    app.friends = kept.friends
    if app.plan == nil { app.off.insert(.plan) }
    if app.messages == nil { app.off.insert(.messages) }
    if app.friends == nil { app.off.insert(.friends) }
    return app
  }

  /// Takes over from the earlier version, once, and has the lock look. False when what's there can't
  /// be read or saved yet.
  private func ready(_ lock: any StartingLock, at now: Date, in calendar: Calendar) async -> Bool {
    if lock.isFirstTime {
      var start = Beginning.nothing
      var isLost = false
      // This version's own settings are newer than anything the earlier one left.
      if let copy = await phone.settings() {
        start = .backup(copy)
      } else {
        switch await phone.readEarlier(in: calendar) {
        // Apps may be locked: nothing is changed, and it's asked again.
        case .shut: return false
        case .app(let earlier, let wasEnded):
          if earlier.isSetUp {
            start = .earlier(earlier.handOver(at: now, in: calendar, wasEnded: wasEnded))
          }
        case .lost: isLost = true
        case .nothing: break
        }
      }
      guard let nights = await phone.readEarlierNights(in: calendar) else { return false }
      // Noted first: after `begin` nobody would ask again.
      if isLost { await phone.setLost(true) }
      await phone.stopEarlierPlaces()
      await lock.begin(with: start, nights: nights, at: now)
      // The lock stops being new as soon as it has saved what it was given.
      guard !lock.isFirstTime else { return false }
    } else if lock.usual() == nil, let copy = await phone.settings() {
      // Its own files were lost and iPhone still had its timers.
      for command in copy.commands { _ = await lock.send(command, at: now) }
    }
    await phone.clearEarlier()
    await lock.look(at: now)
    await phone.keepSettings(of: lock)
    return true
  }
}
