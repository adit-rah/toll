import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// A look that never ended, or a way out that was put to sleep, is minded for hours. The looks that come of
/// that change nothing by themselves: a phone with such a mark is locked and open at the same minutes as one
/// without it, and at some time they stop.
struct MindedNightBreakerTests {
  /// Counts what each look asks of Screen Time.
  final class Counter: ScreenTime, LockDisk {
    let phone: MadeUpIPhone
    var calls = 0
    init(_ phone: MadeUpIPhone) { self.phone = phone }
    private func one<T>(_ body: () -> T) -> T {
      calls += 1
      return body()
    }
    func timers() -> [String] { one { phone.timers() } }
    func start(_ name: String, _ hours: TimerHours) -> Bool { one { phone.start(name, hours) } }
    func stop(_ names: [String]) { one { phone.stop(names) } }
    func shut(_ shield: String, _ apps: AppChoice) { one { phone.shut(shield, apps) } }
    func open(_ shield: String) { one { phone.open(shield) } }
    func isShut(_ shield: String) -> Bool { one { phone.isShut(shield) } }
    func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
    func look(at name: String) -> OnDisk { phone.look(at: name) }
    func put(_ data: Data, at name: String) -> Bool { phone.put(data, at: name) }
    func remove(_ name: String) { phone.remove(name) }
    func move(_ name: String, to other: String) -> Bool { phone.move(name, to: other) }
    func hasEarlierLock() -> Bool { phone.hasEarlierLock() }
    func stamp(of name: String) -> Stamp { phone.stamp(of: name) }
  }

  /// A phone and what wakes its lock.
  final class Life {
    let lived: Lived
    let phone: MadeUpIPhone
    let counter: Counter
    var looks: [Date] = []
    init(_ other: Lived) throws {
      lived = Lived(copying: other)
      phone = try #require(lived.phone as? MadeUpIPhone)
      counter = Counter(phone)
      phone.now = lived.now
    }
    func look(_ wake: LockWake, _ command: LockCommand? = nil) {
      let (phone, counter, lived) = (phone, counter, lived)
      looks.append(lived.now)
      _ = LookTurn.take(
        command, wake, alone: { $0() },
        {
          var known = PhoneLock.Known()
          (known.access, known.phone, known.ticks) = (.allowed, "this phone", phone.ticks)
          return PhoneLock(counter, counter, in: lived.calendar, known, clock: { phone.now })
        }, now: { _ in phone.now },
        { lock, now, wake, command in
          LockRun(lock, in: lived.calendar, opensStrays: false)
            .wake(wake, command, id: lived.newID(), at: now)
        })
    }
    func minute() {
      lived.now += 60
      phone.ticks?.seconds += 60
      for _ in 0..<10 {
        let calls = phone.calls(at: lived.now)
        if calls.isEmpty { return }
        for call in calls { look(call) }
      }
      Issue.record("the timers never came to rest at \(lived.now)")
    }
    func set(_ marks: [(since: Date, wayOut: String?)]) {
      let all = marks.map { mark -> [String: Any] in
        var one: [String: Any] = [
          "id": UUID().uuidString, "since": mark.since.timeIntervalSinceReferenceDate,
        ]
        one["wayOut"] = mark.wayOut
        return one
      }
      phone.files[LockFiles.looking] = try? JSONSerialization.data(withJSONObject: all)
    }
  }

  enum Change: Sendable {
    case ask(LockCommand)
    /// The phone flies this many hours east.
    case zone(String)
    /// Somebody sets the clock.
    case clock(TimeInterval)
  }
  struct Story: Sendable, CustomTestStringConvertible {
    var name: String
    var at: [(Int, Change)]
    var testDescription: String { name }
  }
  /// In minutes after 1 am, when the look is ended.
  static let stories = [
    Story(name: "nothing", at: []),
    Story(
      name: "5 minutes, twice",
      at: [(9, .ask(.unlock(.fiveMinutes))), (171, .ask(.unlock(.fiveMinutes)))]),
    Story(
      name: "urgent and help", at: [(23, .ask(.unlock(.urgent))), (100, .ask(.unlockForHelp))]),
    Story(name: "help, locked again", at: [(23, .ask(.unlockForHelp)), (40, .ask(.lockAgain))]),
    Story(name: "up early", at: [(318, .ask(.imUp))]),
    Story(name: "a flight east", at: [(63, .zone("Europe/Paris"))]),
    Story(name: "a flight west", at: [(63, .zone("Asia/Tokyo")), (400, .zone("America/Toronto"))]),
    Story(name: "clock back", at: [(63, .clock(-7200)), (150, .clock(7200))]),
    Story(name: "clock on", at: [(63, .clock(5 * 3600))]),
    Story(name: "clock a day back", at: [(63, .clock(-86_400))]),
  ]

  static func night() throws -> Lived {
    let lived = Lived(onIPhone: true)
    lived.ids = Dice(seed: 7)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(11, 30))))
    lived.use(to: try lived.date(8, 1))
    return lived
  }

  @Test(arguments: stories) func itChangesNothing(_ story: Story) throws {
    let before = try Self.night()
    #expect(before.isShut)
    var worst = (looks: 0, calls: 0, last: 0)
    var wrong: [String] = []
    for phase in stride(from: 0, to: 20, by: 7) {
      let (hurt, whole) = (try Life(before), try Life(before))
      let isWayOut = phase % 2 == 1
      hurt.set([(hurt.lived.now - 60 * Double(phase), isWayOut ? "wayout.1" : nil)])
      hurt.look(.timer("retry.x", isStart: true))
      whole.look(.timer("retry.x", isStart: true))
      for minute in 1...(36 * 60) {
        for (at, change) in story.at where at == minute {
          for life in [hurt, whole] {
            switch change {
            case .ask(let command): life.look(.app, command)
            case .zone(let name):
              life.lived.calendar.timeZone = try #require(TimeZone(identifier: name))
            case .clock(let seconds): life.lived.now += seconds
            }
          }
        }
        hurt.minute()
        whole.minute()
        if hurt.lived.isShut != whole.lived.isShut {
          wrong.append(
            "\(phase), \(minute) min: \(hurt.lived.isShut ? "locked" : "open") only with the mark")
          // Healed sooner than the other is no fault: from here it's another life.
        }
        if let what = hurt.lived.broken(), whole.lived.broken() == nil {
          wrong.append("\(phase), \(minute) min: \(what)")
        }
      }
      let own = hurt.looks.count - whole.looks.count
      let start = before.now
      let ones = Set(whole.looks)
      let last = hurt.looks.last { !ones.contains($0) }.map {
        Int($0.timeIntervalSince(start) / 60)
      }
      worst = (
        max(worst.looks, own), max(worst.calls, hurt.counter.calls - whole.counter.calls),
        max(worst.last, last ?? 0)
      )
    }
    print(
      "NIGHT \(story.name): \(worst.looks) looks more, \(worst.calls) calls more, last at \(worst.last) min; \(wrong.count) wrong"
    )
    #expect(wrong.isEmpty, "\(wrong.prefix(6))")
    #expect(worst.last < 15 * 60, "still looking \(worst.last) minutes later")
  }
}
