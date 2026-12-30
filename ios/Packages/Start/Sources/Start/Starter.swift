import EarlierFiles
import Foundation
import Promises
import SavedFiles
import Synchronization

/// Starts the app's parts, in order. Whatever fails, the app opens and says which part is off.
///
/// It's the only holder of the parts, and it's asked again at every return to the front. A part that
/// started is kept and handed out again, so no two ever write one file, and one that couldn't be is
/// tried again. Every step can be done again, so one that was cut off is finished the next time.
public actor Starter {
  let phone: any StartingPhone
  private var kept = Kept()
  private var running: (turn: Int, isDeletion: Bool, task: Task<Started, Never>)?
  private var turns = 0
  /// How many deletions have been asked for. A start from before one begins nothing afterwards.
  private var deletions = 0
  /// How many are at work. Kept where it can be read without waiting for this actor.
  private let deleting = Mutex(0)
  /// `begin` is the one call that can bring data back, so a deletion waits for it, however long.
  private var beginning: Task<Void, Never>?
  private var door = Door()
  private let patience: Duration
  /// For someone who wants out.
  nonisolated let countdown: Countdown

  /// A deletion waits `patience` at most for a command that's still at work.
  public init(
    _ phone: any StartingPhone, patience: Duration = .seconds(3), countdown: Countdown = .real
  ) {
    self.phone = phone
    self.countdown = countdown
    self.patience = patience
  }

  /// Asked twice at once, it runs once.
  public func start(at now: Date, in calendar: Calendar) async -> Started {
    if let running { return await running.task.value }
    return await alone { await $0.run(at: now, in: calendar) }
  }

  /// What `start` gives once a part that was still being read has answered. Nil when none were. It
  /// comes back at the first answer: one that never comes mustn't hide the others.
  public func rest(at now: Date, in calendar: Calendar) async -> Started? {
    let slow = [
      ending(kept.clearing), ending(kept.readying), ending(kept.planning), ending(kept.writing),
      ending(kept.meeting),
    ].compactMap { $0 }
    guard !slow.isEmpty else { return nil }
    await firstEnd(of: slow)
    return await start(at: now, in: calendar)
  }

  /// Told each time something that was answered couldn't be saved.
  public nonisolated func whenUnsaved(_ hear: @escaping @Sendable () -> Void) {
    phone.whenUnsaved(hear)
  }

  /// For the host whose pages are on the screen.
  nonisolated let hears = LockHears()
  nonisolated let firstPage = FirstPage()
  nonisolated let threads = LockThreads()

  /// Around the commands of one tap. What's asked of the lock is written down before the answers that go
  /// with it, so setup is never over on the disk with its lock forgotten.
  nonisolated func tap(_ lock: (any LockPart)?) -> Tap {
    phone.holdAnswers()
    let ahead = (lock as? DooredLock)?.ahead
    return Tap { [phone] in
      Task.detached {
        await ahead?.written()
        phone.letAnswersGo()
      }
    }
  }

  /// Comes back once all that was asked is done and on the disk, before iPhone may stop the app.
  public func settled() async {
    let lock = kept.doored?.ahead
    _ = await soon(
      Task { [phone, threads] in
        await lock?.settled()
        await phone.settled()
        await Task(executorPreference: threads.said) {}.value
      }, within: patience)
  }

  public func deletionRead(at now: Date) async { await phone.deletionRead(at: now) }

  /// The one way to delete while the app is open. The parts are let go first, so none of them writes
  /// back what's being erased, and the screens take the new ones. It waits a while for a start that's
  /// under way, and no longer: deleting opens apps, and nothing may hold that back.
  public func deleteEverything(at now: Date, in calendar: Calendar) async -> Started {
    deletions += 1
    deleting.withLock { $0 += 1 }
    defer { deleting.withLock { $0 -= 1 } }
    // Apps first: nothing is waited for with them shut.
    if beginning != nil { await phone.openEverything() }
    while let current = running {
      if current.isDeletion {
        _ = await current.task.value
      } else if await soon(current.task, within: patience) == nil {
        break
      }
    }
    // Whatever may be writing still gets as long.
    if let clearing = kept.clearing { _ = await soon(clearing, within: patience) }
    if let readying = kept.readying { _ = await soon(readying, within: patience) }
    if let filling = kept.filling { _ = await soon(filling, within: patience) }
    if let choosing = kept.choosing { _ = await soon(choosing, within: patience) }
    while let beginning { await beginning.value }
    return await alone(isDeletion: true) {
      await $0.letGo()
      let result = await $0.phone.deleteEverything(at: now)
      return await $0.run(at: now, in: calendar, after: result ?? .notBegun)
    }
  }

  /// "It's urgent" with no lock to ask. When apps lock again, or nil when nobody can promise that they
  /// do.
  public nonisolated func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async
    -> Date?
  {
    // A timer left behind by a deletion would be all there is of a lock.
    guard deleting.withLock({ $0 == 0 }) else {
      await phone.openEverything()
      return nil
    }
    return await soon(
      Task(executorPreference: threads.withoutLock) { [phone] in
        await phone.openAnyway(way, at: now, in: calendar)
      }, within: openingPatience, by: countdown)
      ?? nil
  }

  /// Whether the app was opened from the menu on a locked app. True only once.
  public nonisolated func isFromLockedMenu(at now: Date) async -> Bool {
    await phone.isFromLockedMenu(at: now)
  }

  /// Before a start that someone asked for with "Try again".
  public nonisolated func readAgain() async { await phone.readAgain() }

  /// The page that says something was lost has been seen.
  public func sawLost() async {
    // An answer from before this would say it once more.
    kept.asking = nil
    await phone.setLost(false)
  }

  /// Nothing else starts until `work` is done.
  private func alone(
    isDeletion: Bool = false, _ work: @escaping @Sendable (isolated Starter) async -> Started
  ) async -> Started {
    turns += 1
    let turn = turns
    let task = Task {
      let started = await work(self)
      if running?.turn == turn { running = nil }
      return started
    }
    running = (turn, isDeletion, task)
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
    // Nothing could be written down, so nothing was deleted.
    if asked?.began == false { app.deletion = .notBegun }
    // Before anything else is read or written.
    let phone = phone
    let isFirst = kept.doored == nil
    let cleared = await answer(kept, \.clearing, within: phone.startWaits.lock) {
      let isCovered = await phone.prepareFolders()
      let deletion = await phone.finishDeletion(at: now)
      if isFirst { LockNote.dropOld(phone) }
      return Cleared(isCovered: isCovered, deletion: deletion)
    }
    let began = asked.flatMap { $0.began ? $0 : nil }
    guard let cleared else {
      // Silence isn't "nothing to finish", so nothing new starts. What was in before stays.
      app.stays = began?.stays ?? []
      if let began { app.deletion = began.ending }
      app.lock = kept.doored
      app.plan = kept.plan
      app.messages = kept.messages
      app.friends = kept.friends
      if app.lock == nil { app.reading.insert(.lock) }
      if app.plan == nil { app.reading.insert(.plan) }
      if app.messages == nil { app.reading.insert(.messages) }
      if app.friends == nil { app.reading.insert(.friends) }
      app.maySetUp = false
      return app
    }
    let isCovered = cleared.isCovered
    if !isCovered { app.off.insert(.folders) }
    if let erased = cleared.deletion ?? began {
      app.stays = erased.stays
      app.deletion = erased.ending
      // What's left that setup needn't wait for is told by how it ended, and turns nothing off.
      if !erased.canStartAgain { app.off.insert(.deletion) }
      if !erased.canStartAgain {
        await letGo()
        app.maySetUp = false
        app.off.formUnion([.lock, .plan, .messages, .friends])
        if erased.left.contains(.locks), let seat = await phone.lock() {
          app.lock = WayOut(seat.part, phone)
        }
        return app
      }
    }

    let (kept, door, asked) = (kept, door, deletions)
    kept.doored?.ahead?.isBack()
    let readied = await readied(kept, at: now, in: calendar, before: asked)
    // One that's still waiting has said nothing: no part may work from it.
    let seat = readied?.seat
    if readied?.isRefused == true { app.off.insert(.handOver) }
    // Right after its look. A lock that stands in has made its nights up.
    if isCovered, asked == deletions, case .real(let lock) = seat {
      await answer(kept, \.filling) { await phone.keepNights(of: lock, at: now, in: calendar) }
    }
    if let seat, kept.doored == nil {
      kept.doored =
        switch seat {
        case .real(let lock):
          DooredLock(
            LockAhead(lock: lock, phone: phone, door: door, hears: hears, threads: threads), door,
            phone)
        case .standIn(let lock): DooredLock(lock, door, phone)
        }
    }
    // Before the plan reads the lock. Its file may have been shut the last time.
    // Given up on, it goes on: the file stays as it is, and what's asked meanwhile comes after
    // what was left, whenever that's read.
    if seat != nil, let ahead = kept.doored?.ahead {
      await answer(kept, \.takingLeft) {
        await Task.detached(executorPreference: OwnThread("asked of the lock, left")) {
          await ahead.takeLeft()
        }.value
      }
    }
    // Through the door, so that a deletion waits for it.
    if readied?.isLate == true, let doored = kept.doored {
      Task { [hears] in
        await doored.look(at: now)
        hears.changed()
      }
    }
    // A lock that was in before stays, however long its new look takes.
    app.lock = readied != nil && seat == nil ? nil : kept.doored
    if app.lock == nil { app.off.insert(.lock) }
    if readied == nil, app.lock == nil { app.reading.formUnion([.lock, .plan, .messages]) }
    app.lostSomething = await answer(kept, \.asking, { await phone.isLost() }) == true
    if app.lostSomething { app.off.insert(.handOver) }

    // On coming back. A part that's made now does this itself, as it reads its file.
    if kept.plan != nil || kept.messages != nil {
      await answer(kept, \.saving) { await phone.saveWhatWaits() }
    }
    // The plan keeps a health answer, so it needs the covered folder.
    if kept.plan == nil, isCovered, let seat, let lock = app.lock {
      let keeps = seat.isReal
      let isFromEarlier = kept.isFromEarlier
      let given = kept.copy
      let planned = await onceMore(kept, \.planning) {
        let made = await phone.plan(lock: lock, keeps: keeps)
        // A lock that's set up with no plan can't say what was answered about health. Worked out
        // at every opening from what's saved, so closing the app part way loses nothing. The plan
        // is told before anybody else has it.
        if !isFromEarlier, let made {
          var copy = given
          if copy == nil { copy = await phone.settings() }
          if let copy { _ = await made.send(.restored(justTheLock: copy.justTheLock), at: now) }
        }
        return made
      }
      if let made = planned {
        kept.plan = made.map { DooredPlan($0, door) }
      }
    }
    if let plan = kept.plan {
      _ = await soon(
        Task { await plan.settle(at: now) }, within: phone.startWaits.part)
      if let choice = plan.justTheLockChoice() {
        await answer(kept, \.choosing) { await phone.keepJustTheLock(choice) }
      }
    }
    if kept.messages == nil, let plan = kept.plan, let seat {
      let keeps = seat.isReal
      let made = await onceMore(kept, \.writing) { await phone.messages(plan: plan, keeps: keeps) }
      if let made {
        kept.messages = made.map {
          MessageParts(
            messages: DooredMessages($0.messages, door), outbox: DooredOutbox($0.outbox, door))
        }
      }
    }
    if kept.friends == nil {
      if let made = await onceMore(kept, \.meeting, { await phone.friends() }) {
        kept.friends = made.map {
          FriendParts(
            friends: DooredFriends($0.friends, door), letters: DooredLetters($0.letters, door),
            post: DooredPost($0.post, door))
        }
      }
    }

    app.plan = kept.plan
    app.messages = kept.messages
    app.friends = kept.friends
    if kept.planning != nil { app.reading.formUnion([.plan, .messages]) }
    if kept.writing != nil { app.reading.insert(.messages) }
    if kept.meeting != nil { app.reading.insert(.friends) }
    if app.planState(at: now) != .notMade { app.maySetUp = false }
    if app.plan == nil { app.off.insert(.plan) }
    if app.messages == nil { app.off.insert(.messages) }
    if app.friends == nil { app.off.insert(.friends) }
    app.off.subtract(app.reading)
    return app
  }

  /// What one step gives, or nil when it's still at it after `limit`. It goes on, and the next start
  /// asks the same one, so nothing is ever at work twice.
  @discardableResult
  private func answer<T: Sendable>(
    _ kept: Kept, _ step: ReferenceWritableKeyPath<Kept, Task<T, Never>?>,
    within limit: Duration? = nil, _ work: @escaping @Sendable () async -> T
  ) async -> T? {
    let task = kept[keyPath: step] ?? Task { await work() }
    kept[keyPath: step] = task
    guard let done = await soon(task, within: limit ?? phone.startWaits.part) else { return nil }
    kept[keyPath: step] = nil
    return done
  }

  /// A "no" that came after its start had given up may be from before the phone was unlocked, so
  /// it's asked once more. Once: a part that's always slow to say no mustn't be asked for ever.
  private func onceMore<T: Sendable>(
    _ kept: Kept, _ step: ReferenceWritableKeyPath<Kept, Task<T?, Never>?>,
    _ work: @escaping @Sendable () async -> T?
  ) async -> T?? {
    let isLate = kept[keyPath: step] != nil
    if !isLate { kept.askedAgain.remove(step) }
    let done = await answer(kept, step, work)
    guard isLate, case .some(.none) = done, kept.askedAgain.insert(step).inserted else {
      return done
    }
    return await answer(kept, step, work)
  }

  /// Gets the lock ready and keeps it. Nil when it's still at it after a while: another program may
  /// hold its file for as long as it likes. It goes on, and it's the same one that's waited for next.
  private func readied(
    _ kept: Kept, at now: Date, in calendar: Calendar, before asked: Int
  ) async -> Readied? {
    if let earlier = kept.readying {
      guard let done = await soon(earlier, within: phone.startWaits.lock) else { return nil }
      kept.readying = nil
      kept.lock = done.seat
      // It's handed out as it is. A look that's always slower than a start waits for would
      // otherwise keep the lock out for good, so the new one is taken behind.
      if done.seat != nil { return Readied(seat: done.seat, isLate: true) }
    }
    let before = kept.lock
    let task = Task { () -> Readied in
      var seat = before
      if seat == nil { seat = await phone.timed("lock mark") { await phone.lock() } }
      if case .real(let lock) = seat, !(await ready(lock, at: now, in: calendar, before: asked)) {
        return Readied(seat: nil, isRefused: true)
      }
      return Readied(seat: seat)
    }
    kept.readying = task
    guard let done = await soon(task, within: phone.startWaits.lock) else { return nil }
    kept.readying = nil
    kept.lock = done.seat
    return done
  }

  /// Takes over from the earlier version, once, and has the lock look. False when what's there can't
  /// be read or saved yet.
  private func ready(
    _ lock: any StartingLock, at now: Date, in calendar: Calendar, before asked: Int
  ) async -> Bool {
    if lock.isFirstTime {
      var start = Beginning.nothing
      var isLost = false
      // This version's own settings are newer than anything the earlier one left.
      if let copy = await phone.settings() {
        start = .backup(copy)
        kept.copy = copy
      } else {
        switch await phone.readEarlier(in: calendar) {
        // Apps may be locked: nothing is changed, and it's asked again.
        case .shut: return false
        case .app(let earlier, let wasEnded):
          if earlier.isSetUp {
            start = .earlier(earlier.handOver(at: now, in: calendar, wasEnded: wasEnded))
            kept.isFromEarlier = true
          }
        case .lost: isLost = true
        case .nothing: break
        }
      }
      // Without them the lock begins all the same. The file of all nights asks for them again.
      let nights = await phone.readEarlierNights(in: calendar) ?? []
      // Noted first: after `begin` nobody would ask again.
      if isLost { await phone.setLost(true) }
      await phone.stopEarlierPlaces()
      // Nothing is waited for between this and the next line, so a deletion can't slip in.
      guard asked == deletions else { return false }
      let begin = Task { [start] in
        await withTaskExecutorPreference(threads.lock) {
          await lock.begin(with: start, nights: nights, at: now)
        }
        beginning = nil
      }
      beginning = begin
      await begin.value
      // The lock stops being new as soon as it has saved what it was given.
      guard !lock.isFirstTime else { return false }
    } else if lock.usual() == nil, let copy = await phone.settings() {
      // Its own files were lost and iPhone still had its timers.
      kept.copy = copy
      for command in copy.commands { _ = await lock.send(command, at: now) }
    }
    // Only tidying, and begun again by the next launch, so no page waits for it. The lock is
    // readied at every start, and this is kept so that it runs once.
    if kept.tidied == nil {
      kept.tidied = Task { [phone] in
        await phone.timed("clearEarlier") { await phone.clearEarlier() }
      }
    }
    await phone.timed("lock look") {
      await withTaskExecutorPreference(threads.lock) { await lock.look(at: now) }
    }
    // Settings from before a deletion are not to come back.
    guard asked == deletions else { return false }
    await phone.keepSettings(of: lock)
    return true
  }
}
