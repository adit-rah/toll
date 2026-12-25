import Foundation
import Promises
import Proof
import StandIns
import Synchronization
import Testing

struct RealLockTests {
  /// Runs lives on the real lock and returns, by kind, the seeds it broke in and the shortest story.
  static func run(_ seeds: Range<Int>, isBad: Bool, days: Int = 60) async -> [String] {
    let atOnce = ProcessInfo.processInfo.activeProcessorCount
    let found = await withTaskGroup(of: [(Int, RealFault)].self) { group in
      var all: [(Int, RealFault)] = []
      for (place, seed) in seeds.enumerated() {
        if place >= atOnce, let done = await group.next() { all += done }
        group.addTask { await one(seed, isBad: isBad, days: days) }
      }
      for await done in group { all += done }
      return all
    }
    return Dictionary(grouping: found, by: \.1.kind).sorted { $0.key < $1.key }.map { kind, all in
      let sorted = all.sorted { ($0.1.steps.count, $0.0) < ($1.1.steps.count, $1.0) }
      let first = sorted[0]
      return "## \(kind): \(all.count) lives, seeds \(sorted.prefix(6).map(\.0)), \(first.1.what)\n"
        + first.1.steps.map { "    \($0)" }.joined(separator: "\n")
    }
  }

  private static func one(_ seed: Int, isBad: Bool, days: Int) async -> [(Int, RealFault)] {
    let made = Mutex<RealPhone?>(nil)
    let rules = await Lives.run(Life(number: seed), days: days) { person, _ in
      let phone = RealPhone(person, seed: seed, isBad: isBad)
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
    let found = await Self.run(0..<count(of: 1000, orOnABranch: 30), isBad: false)
    #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
  }

  @Test func theLivesBreakNoPromiseOnABadPhone() async {
    let found = await Self.run(0..<count(of: 1000, orOnABranch: 30), isBad: true)
    // The faults are in `RealFaultsTests`, shortest first. Seeds: 6 full disk, 50 lost file.
    withKnownIssue("The lock breaks a promise on a phone that loses its file or fills up") {
      #expect(found.isEmpty, "\(found.joined(separator: "\n"))")
    }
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
