import Foundation
import Promises
import Synchronization
import Testing

@testable import Start

/// The same taps on two iPhones, one where nothing ever goes wrong. On the other the lock is stuck, its
/// disk is full or shut, iPhone takes no timers, or the app is closed and opened again.
@MainActor @Suite(.serialized) struct RandomAsksBreakerTests {
  enum About: String, CaseIterable { case rules, usual, daytime, today, pause, tonight }
  nonisolated static let kept = DaytimeLock(
    id: UUID(), name: "Late", weekdays: Set(1...7), from: TimeOfDay(20, 30), to: TimeOfDay(21, 0))
  nonisolated static let other = UUID()

  private final class Run {
    var someone: Someone
    /// Taps that nobody has answered yet.
    let open = Mutex<[Int: About]>([:])
    /// When each was last tapped. No two taps are at the same second, so that tells which one it was.
    var lastTap: [About: Date] = [:]
    /// The taps that a page said weren't done, or weren't saved when the app was closed.
    var said: Set<Date> = []
    var unanswered: Set<About> = []
    var trail: [String] = []
    init(_ someone: Someone) { self.someone = someone }
  }

  private func command(_ about: About, _ dice: inout LifeDice, _ now: Date, _ night: Date)
    -> LockCommand
  {
    let pick = Int.random(in: 0..<6, using: &dice)
    switch about {
    case .rules: return .setRules(NightRules(unlocksAWeek: pick + 1))
    case .usual:
      return .setUsual(
        UsualHours(every: .init(lock: TimeOfDay(22, pick * 10), unlock: TimeOfDay(6, pick * 5))))
    case .daytime:
      if pick < 3 { return .deleteDaytime(Self.other) }
      return .saveDaytime(
        DaytimeLock(
          id: Self.other, name: "Work \(pick)", weekdays: Set(1...7), from: TimeOfDay(8, pick),
          to: TimeOfDay(9, 0)))
    case .today: return pick < 3 ? .skipDaytimeToday(Self.kept.id) : .unskipDaytime(Self.kept.id)
    case .pause: return pick < 3 ? .pause(.away, until: nil) : .resume
    case .tonight:
      switch pick {
      case 0, 1: return .skipTonight
      case 2, 3: return .useUsualTonight
      default:
        return .tonight(
          Span(lock: night + Double(pick) * 600, unlock: night + 8 * 3600 + Double(pick) * 300))
      }
    }
  }

  /// Which taps the page says no to, and no others.
  private func looks(_ run: Run) {
    let host: AppHost = run.someone.host
    let page = host.snapshot()
    guard page.refusalSaid != nil else { return }
    if let refusal = host.refusal {
      run.said.insert(refusal.asked)
    } else if let undone = host.ahead?.undone(at: page.now) {
      run.said.formUnion(undone.asks.map(\.one.at))
    }
  }

  private func tap(_ run: Run, _ command: LockCommand, _ about: About, _ step: Int) async {
    run.lastTap[about] = run.someone.now
    run.unanswered.remove(about)
    let host: AppHost = run.someone.host
    run.open.withLock { $0[step] = about }
    Task {
      _ = await host.carryOut(.send(.lock(command)))
      run.open.withLock { $0[step] = nil }
      if run.someone.host === host { looks(run) }
    }
    for _ in 0..<20 where run.open.withLock({ $0[step] != nil }) {
      try? await Task.sleep(for: .milliseconds(5))
    }
  }

  private func reopen(_ run: Run) async {
    let old = run.someone
    // Nobody was told that these were done.
    run.unanswered.formUnion(run.open.withLock { Array($0.values) })
    run.open.withLock { $0 = [:] }
    await old.host.ahead?.written()
    if old.host.snapshot().facts.value(.lockUnsaved, at: old.now) == true {
      run.said.formUnion(old.host.ahead?.unsaved.map(\.one.at) ?? [])
    }
    let next = Someone(on: old.iPhone.asItIs())
    next.iPhone.stick()
    next.now = old.now
    await next.launch()
    run.someone = next
    old.iPhone.stick()
    old.iPhone.set { ($0.isFull, $0.isFolderSealed, $0.takesNoTimer) = (false, false, false) }
  }

  private func pass(_ seconds: TimeInterval, _ someone: Someone) {
    someone.iPhone.set { $0.ticks += seconds }
    someone.now += seconds
  }

  /// What's different, that they were told is as they asked.
  private func life(_ seed: UInt64, from start: Someone) async -> String? {
    var dice = LifeDice(state: seed)
    let run = Run(await start.reopened())
    let quick = await start.reopened()
    let night = start.host.snapshot().lock.span?.lock ?? start.now
    for step in 0..<14 {
      let someone = run.someone
      let roll = Int.random(in: 0..<20, using: &dice)
      switch roll {
      case 0..<11:
        guard let about = About.allCases.randomElement(using: &dice) else { break }
        let command = command(about, &dice, someone.now, night)
        run.trail.append("\(step) \(about): \(short(command))")
        pass(1, someone)
        pass(1, quick)
        await tap(run, command, about, step)
        _ = await quick.host.carryOut(.send(.lock(command)))
        await quick.host.settled()
      case 11, 12:
        run.trail.append("\(step) stuck")
        someone.iPhone.stick(.lockWait)
      case 13:
        run.trail.append("\(step) free")
        someone.iPhone.stick()
      case 14:
        let isFull = !someone.iPhone.state.withLock { $0.isFull }
        run.trail.append("\(step) full \(isFull)")
        someone.iPhone.set { $0.isFull = isFull }
        // They made room somewhere else, and are back.
        let host: AppHost = someone.host
        if !isFull { Task { await host.refresh() } }
      case 15:
        // Restarted, and the app is woken before the iPhone is unlocked for the first time.
        run.trail.append("\(step) restarted")
        someone.iPhone.set { $0.isFolderSealed = true }
        await reopen(run)
        run.someone.iPhone.set { $0.isFolderSealed = false }
        await run.someone.front()
      case 16:
        let takesNone = !someone.iPhone.state.withLock { $0.takesNoTimer }
        run.trail.append("\(step) no timers \(takesNone)")
        someone.iPhone.set { $0.takesNoTimer = takesNone }
      case 17, 18:
        run.trail.append("\(step) closed and opened")
        await reopen(run)
      default:
        run.trail.append("\(step) 20 min")
        pass(1200, someone)
        pass(1200, quick)
      }
      try? await Task.sleep(for: .milliseconds(20))
      looks(run)
    }
    // All is well again, and they look at the page twice.
    let last = run.someone
    last.iPhone.stick()
    last.iPhone.set { ($0.isFull, $0.isFolderSealed, $0.takesNoTimer) = (false, false, false) }
    await last.front()
    await last.host.settled()
    looks(run)
    await reopen(run)
    await run.someone.host.settled()
    // Each reason is said for a minute, and then the next one has its turn.
    for _ in 0..<6 {
      looks(run)
      pass(61, run.someone)
      pass(61, quick)
    }
    await quick.front()
    await quick.host.settled()
    return differs(run, quick)
  }

  private func differs(_ run: Run, _ quick: Someone) -> String? {
    let (ours, should) = (run.someone.host.snapshot(), quick.host.snapshot())
    var wrong: [String] = []
    func check(_ about: [About], _ here: String, _ there: String) {
      guard here != there else { return }
      if about.contains(where: { run.unanswered.contains($0) }) { return }
      if about.contains(where: { run.lastTap[$0].map(run.said.contains) == true }) { return }
      wrong.append("\(about.map(\.rawValue)): \(here), should be \(there)")
    }
    check([.rules], "\(ours.rules)", "\(should.rules)")
    check(
      [.usual], "\(ours.usual?.byWeekday[1] as Any)",
      "\(should.usual?.byWeekday[1] as Any)")
    func others(_ all: [DaytimeLock]) -> String { all.map(\.name).sorted().joined(separator: ", ") }
    check([.daytime], others(ours.daytime), others(should.daytime))
    check([.today, .pause], "\(ours.lock.skippedToday)", "\(should.lock.skippedToday)")
    check(
      [.pause, .tonight, .usual], "\(ours.lock.state) \(ours.lock.span as Any)",
      "\(should.lock.state) \(should.lock.span as Any)")
    return wrong.isEmpty
      ? nil
      : (wrong + ["  " + run.trail.joined(separator: "; ")]).joined(separator: "\n")
  }

  private func short(_ command: LockCommand) -> String {
    switch command {
    case .setRules(let rules): "rules \(rules.unlocksAWeek ?? 0)"
    case .setUsual(let usual): "usual \(usual.byWeekday[1].map { "\($0.lock)" } ?? "")"
    case .saveDaytime(let lock): "save \(lock.name)"
    case .deleteDaytime: "delete"
    case .skipDaytimeToday: "skip"
    case .unskipDaytime: "unskip"
    default: "\(command)"
    }
  }

  /// `RUNS=25` lives all 200, which takes ten minutes of a processor's time. `FIRST_LIFE` begins further on.
  @Test(arguments: 0..<8) func theLastTapWinsOrTheyreTold(_ part: Int) async throws {
    let start = await Someone.ready("tonight", hour: 14)
    _ = await start.host.carryOut(.send(.lock(.saveDaytime(Self.kept))))
    await start.host.settled()
    var bad: [String] = []
    let each = Int(ProcessInfo.processInfo.environment["RUNS"] ?? "") ?? 1
    let first = Int(ProcessInfo.processInfo.environment["FIRST_LIFE"] ?? "") ?? 0
    for seed in (first + part * each)..<(first + (part + 1) * each) {
      let wrong = await life(UInt64(seed), from: start)
      if let wrong { bad.append("run \(seed): \(wrong)") }
      FileHandle.standardError.write(Data("LIFE \(seed) \(wrong ?? "ok")\n".utf8))
    }
    #expect(bad.isEmpty, "\(bad.count) of \(each)\n\(bad.joined(separator: "\n"))")
  }
}

extension AppHost {
  fileprivate var ahead: LockAhead? { (started.lock as? DooredLock)?.ahead }
}
