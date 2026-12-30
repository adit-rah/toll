import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// Two programs, of which one goes on at a time.
// Each waits while the other runs.
private final class Turns: @unchecked Sendable {
  private let (mine, theirs) = (DispatchSemaphore(value: 0), DispatchSemaphore(value: 0))
  private var left = 0
  private(set) var isDone = false

  func begin(_ body: @escaping () -> Void) {
    let work = Work(body: body)
    Thread {
      self.theirs.wait()
      work.body()
      self.isDone = true
      self.mine.signal()
    }.start()
  }
  /// The other one takes this many steps.
  func letGo(_ steps: Int) {
    guard !isDone, steps > 0 else { return }
    left = steps
    theirs.signal()
    mine.wait()
  }
  func step() {
    if left == 0 {
      mine.signal()
      theirs.wait()
    }
    left -= 1
  }

  // Handed over once, before the thread starts.
  private struct Work: @unchecked Sendable { var body: () -> Void }
}

/// Calls something before each step, and hands it on to the phone.
private final class Stepped: ScreenTime, LockDisk {
  let phone: MadeUpIPhone
  let step: () -> Void
  init(_ phone: MadeUpIPhone, _ step: @escaping () -> Void) {
    (self.phone, self.step) = (phone, step)
  }

  func timers() -> [String] {
    step()
    return phone.timers()
  }
  func start(_ name: String, _ hours: TimerHours) -> Bool {
    step()
    return phone.start(name, hours)
  }
  func stop(_ names: [String]) {
    step()
    phone.stop(names)
  }
  func shut(_ shield: String, _ apps: AppChoice) {
    step()
    phone.shut(shield, apps)
  }
  func open(_ shield: String) {
    step()
    phone.open(shield)
  }
  func isShut(_ shield: String) -> Bool {
    step()
    return phone.isShut(shield)
  }
  func canRead(_ apps: AppChoice) -> Bool { phone.canRead(apps) }
  func look(at name: String) -> OnDisk {
    step()
    return phone.look(at: name)
  }
  func put(_ data: Data, at name: String) -> Bool {
    step()
    return phone.put(data, at: name)
  }
  func remove(_ name: String) {
    step()
    phone.remove(name)
  }
  func move(_ name: String, to other: String) -> Bool {
    step()
    return phone.move(name, to: other)
  }
  func stamp(of name: String) -> Stamp { phone.stamp(of: name) }
  func hasEarlierLock() -> Bool { phone.hasEarlierLock() }
}

/// The last way out and a look at the lock, each stopped halfway for the other.
struct HalfwayBreakerTests {
  private func locked(startsALock: Bool) throws -> Lived {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: startsALock ? try lived.date(7, 23, 9) : try lived.date(8, 1))
    if startsALock { lived.now += 60 }
    return lived
  }

  /// The look takes `first` steps, the tap up to its `tapSteps`th, the look some more, and so on.
  @Test(arguments: 0..<20, [false, true])
  func bothHalfway(seed: Int, refuses: Bool) throws {
    let startsALock = seed % 2 == 0
    let base = try locked(startsALock: startsALock)
    var dice = Dice(seed: UInt64(seed) &+ 77)
    for _ in 0..<40 {
      let lived = Lived(copying: base)
      let phone = try #require(lived.phone as? MadeUpIPhone)
      let first = Int.random(in: 0..<45, using: &dice)
      if refuses { phone.refuses = { $0.name.hasPrefix(LockBook.wayOutName) } }
      let (turns, began) = (Turns(), lived.now)
      turns.begin {
        var known = PhoneLock.Known()
        (known.phone, known.access) = (phone.id, .allowed)
        let stepped = Stepped(phone) { turns.step() }
        LockRun(
          PhoneLock(stepped, stepped, in: phone.calendar, known, clock: { lived.now }),
          in: phone.calendar
        ).wake(.app, id: UUID(), at: began)
      }
      turns.letGo(first)
      lived.now += 30
      var said = "\(first)"
      let end = BareWayOut(
        phone,
        through: Stepped(phone) {
          let steps = Bool.random(using: &dice) ? 0 : Int.random(in: 0..<12, using: &dice)
          said += " \(steps)"
          turns.letGo(steps)
        },
        wait: { _ in
          said += " wait"
          turns.letGo(12)
        }, forget: phone.removeAnswer
      ).open(at: lived.now, in: lived.calendar).locksAgain
      // With its timer it answers at once, and the look goes on after.
      let isOver = turns.isDone
      turns.letGo(.max)
      if refuses, !isOver { continue }
      #expect((end == nil) == refuses)
      #expect(!lived.isShut, "shut right after: \(said)")
      #expect(lived.wrongAnswer(phone.answer) == nil, "\(said)")
      guard let end else { continue }
      for by in [1.0, 100, 295] {
        lived.now = end - 300 + by
        lived.ask(nil)
        #expect(!lived.isShut, "shut \(by) seconds after: \(said)")
      }
      lived.use(to: end + 60)
      #expect(lived.isShut && lived.broken() == nil, "\(said)")
      #expect(startsALock || lived.book.note?.urgent == 1, "\(said)")
    }
  }
}
