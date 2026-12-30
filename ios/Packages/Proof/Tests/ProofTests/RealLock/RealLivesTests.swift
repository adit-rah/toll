import Foundation
import Promises
import Proof
import StandIns
import Synchronization
import Testing

struct RealLockTests {
  /// Runs lives on the real lock and returns, by kind, the seeds it broke in and the shortest story.
  static func run(_ seeds: Range<Int>, isBad: Bool, days: Int = 60, broken: Broken? = nil)
    async -> [String]
  {
    told(await lived(seeds) { await one($0, isBad: isBad, days: days, broken: broken) }.faults)
  }

  private static func lived(
    _ seeds: Range<Int>, _ one: @escaping @Sendable (Int) async -> [(Int, RealFault)]
  ) async -> (ran: Int, faults: [(Int, RealFault)]) {
    let atOnce = ProcessInfo.processInfo.activeProcessorCount
    return await withTaskGroup(of: [(Int, RealFault)].self) { group in
      var all: (ran: Int, faults: [(Int, RealFault)]) = (0, [])
      for (place, seed) in seeds.enumerated() {
        if place >= atOnce, let done = await group.next() { all = (all.ran + 1, all.faults + done) }
        group.addTask { await one(seed) }
      }
      for await done in group { all = (all.ran + 1, all.faults + done) }
      return all
    }
  }

  private static func told(_ found: [(Int, RealFault)]) -> [String] {
    Dictionary(grouping: found, by: \.1.kind).sorted { $0.key < $1.key }.map { kind, all in
      let sorted = all.sorted { ($0.1.steps.count, $0.0) < ($1.1.steps.count, $1.0) }
      let first = sorted[0]
      return "## \(kind): \(all.count) lives, seeds \(sorted.prefix(6).map(\.0)), \(first.1.what)\n"
        + first.1.steps.map { "    \($0)" }.joined(separator: "\n")
    }
  }

  private static func one(_ seed: Int, isBad: Bool, days: Int, broken: Broken?) async
    -> [(Int, RealFault)]
  {
    let made = Mutex<RealPhone?>(nil)
    let rules = await Lives.run(Life(number: seed), days: days) { person, _ in
      let phone = RealPhone(person, seed: seed, isBad: isBad, broken: broken)
      made.withLock { $0 = phone }
      return RealRig(phone, person)
    }
    var faults = made.withLock { $0?.faults ?? [] }
    // The lives' own rules know nothing of a phone that misbehaves.
    if !isBad {
      // Overdue is what a phone says that opened before it could read its file; the watch above
      // judges whether apps are really shut.
      faults += rules.filter { !$0.what.hasPrefix("still not unlocked") }.map {
        RealFault(kind: "lives: \($0.rule.rawValue)", what: $0.what, steps: $0.steps)
      }
    }
    return faults.map { (seed, $0) }
  }

  @Test func theLivesBreakNoPromiseOnAGoodPhone() async {
    await Self.check("real-good", of: 1000, orOnABranch: 30) {
      await Self.one($0, isBad: false, days: 60, broken: nil)
    }
  }

  @Test func theLivesBreakNoPromiseOnABadPhone() async {
    await Self.check("real-bad", of: 1000, orOnABranch: 30) {
      await Self.one($0, isBad: true, days: 60, broken: nil)
    }
  }

  @Test func theLivesBreakNoPromiseWhileTimeItselfMoves() async {
    await Self.check("real-moving", of: 1000, orOnABranch: 20) { seed in
      var life = MovingLife(seed: seed)
      await life.live()
      return life.phone.faults.map { (seed, $0) }
    }
  }

  /// A lock that only a clock set days ahead had begun, by day, in the evening, after the morning's end
  /// and in the night they chose, whose end by the right clock is another one. In 15 a restart hid a step
  /// of the clock, so the lock can't tell it's right and keeps the end it had.
  @Test(arguments: [15, 331, 335, 374, 400, 436, 445, 474])
  func theClockPutRightEndsWhatOnlyTheWrongOneBegan(seed: Int) async {
    var life = MovingLife(seed: seed)
    await life.live()
    #expect(life.phone.faults.isEmpty, "\(life.phone.faults)")
  }

  /// The long run lives a slice of the seeds on each of its machines, and counts what is printed here.
  private static func check(
    _ name: String, of all: Int, orOnABranch few: Int,
    _ one: @escaping @Sendable (Int) async -> [(Int, RealFault)]
  ) async {
    let environment = ProcessInfo.processInfo.environment
    let to = environment["LIVES_TO"].flatMap { Int($0) } ?? count(of: all, orOnABranch: few)
    let from = environment["LIVES_FROM"].flatMap { Int($0) } ?? 0
    let lives = await lived(from..<to, one)
    for (seed, fault) in lives.faults {
      let steps = fault.steps.map { "    \($0)" }.joined(separator: "\n")
      print("FAILED \(name) \(seed): \(fault.kind): \(fault.what)\n\(steps)\nEND")
    }
    print("LIVES \(name) \(lives.ran)")
    let found = told(lives.faults)
    #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
  }
}

private struct RealRig: Rig {
  let phone: RealPhone
  let plan: any PlanPart
  let messages: (any MessagePart)? = nil
  var lock: any LockPart { phone }

  init(_ phone: RealPhone, _ person: Person) {
    self.phone = phone
    plan = StandInPlan(person)
  }

  func happened(_ event: PhoneEvent, at now: Date, calendar: Calendar) async {
    phone.happened(event, at: now, calendar: calendar)
  }
}
