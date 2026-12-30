import Foundation
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules
@testable import Start

/// The lock's own rules and files on a made-up iPhone, seated where the app seats the real one.
final class MadeLock: StartingLock {
  private final class IPhone: ScreenTime, LockDisk, Sendable {
    struct State {
      var files: [String: Data] = [:]
      /// How often each was written. A real one is a new file each time.
      var writes: [String: Int] = [:]
      var shields: Set<String> = []
      var timers: Set<String> = []
    }
    let state = Mutex(State())

    func timers() -> [String] { state.withLock { Array($0.timers) } }
    func start(_ name: String, _ hours: TimerHours) -> Bool {
      state.withLock { _ = $0.timers.insert(name) }
      return true
    }
    func stop(_ names: [String]) { state.withLock { $0.timers.subtract(names) } }
    func shut(_ shield: String, _ apps: AppChoice) {
      state.withLock { _ = $0.shields.insert(shield) }
    }
    func open(_ shield: String) { state.withLock { _ = $0.shields.remove(shield) } }
    func isShut(_ shield: String) -> Bool { state.withLock { $0.shields.contains(shield) } }
    func canRead(_ apps: AppChoice) -> Bool { apps.data != nil }
    func look(at name: String) -> OnDisk {
      state.withLock { $0.files[name].map(OnDisk.data) ?? .nothing }
    }
    func put(_ data: Data, at name: String) -> Bool {
      state.withLock {
        $0.files[name] = data
        $0.writes[name, default: 0] += 1
      }
      return true
    }
    func remove(_ name: String) { state.withLock { $0.files[name] = nil } }
    func move(_ name: String, to other: String) -> Bool {
      state.withLock {
        $0.files[other] = $0.files.removeValue(forKey: name)
        $0.writes[other, default: 0] += 1
        return $0.files[other] != nil
      }
    }
    func stamp(of name: String) -> Stamp {
      state.withLock { state in state.files[name] == nil ? .none : .file([state.writes[name] ?? 0])
      }
    }
    func hasEarlierLock() -> Bool { false }
  }

  private let iPhone = IPhone()
  /// The iPhone's lock lets one program at a time read and write, so this one does too: otherwise a
  /// look that was under way writes back what a deletion has just taken away.
  private let turn = Mutex(())
  /// Where its files are when not in memory.
  private let folder: SharedFolder?
  private let kept = Mutex((gate: Gate?.none, begins: [String]()))
  private let calendar: Calendar

  init(_ calendar: Calendar, in folder: URL? = nil) {
    self.calendar = calendar
    self.folder = folder.map { SharedFolder(at: $0) }
  }

  var isShut: Bool { !iPhone.state.withLock { $0.shields }.isEmpty }
  /// Anything at all of the lock's on the phone.
  var leftovers: [String] {
    iPhone.state.withLock { Array($0.files.keys) + Array($0.timers) + Array($0.shields) }
  }
  var begins: [String] { kept.withLock { $0.begins } }
  /// The next begins stay under way until the gate is opened.
  func holdsBegins(at gate: Gate) { kept.withLock { $0.gate = gate } }
  /// Its file is gone, and iPhone still has a copy of what matters most.
  func loseTheBook() { iPhone.state.withLock { $0.files[LockFiles.book] = nil } }

  private var disk: any LockDisk {
    if let folder { return folder }
    return iPhone
  }
  private var run: LockRun<PhoneLock> {
    var known = PhoneLock.Known()
    known.phone = "this"
    known.access = .allowed
    return LockRun(PhoneLock(iPhone, disk, in: calendar, known), in: calendar)
  }
  private var lock: PhoneLock { PhoneLock(iPhone, disk, in: calendar, .init()) }

  var isFirstTime: Bool { lock.peek().isFirst }

  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    kept.withLock { $0.begins.append("begin") }
    await kept.withLock { $0.gate }?.wait()
    let apps = AppChoice(data: Data([1]), count: 1)
    turn.withLock { _ in
      _ = run.begin(
        with: LockStart(usual: nil, apps: apps, nights: nights), id: UUID(), at: now)
    }
    kept.withLock { $0.begins.append("begun") }
  }

  func whenChanged(_ hears: @escaping @Sendable () -> Void) {}
  func look(at now: Date) async {
    turn.withLock { _ in _ = run.wake(.app, id: UUID(), at: now) }
  }
  func seen(_ places: [UUID: Bool], at now: Date) async {
    var known = PhoneLock.Known()
    known.places = places
    known.access = .allowed
    turn.withLock { _ in
      let phone = PhoneLock(iPhone, disk, in: calendar, known)
      _ = LockRun(phone, in: calendar).wake(.place, id: UUID(), at: now)
    }
  }
  func status(at now: Date) -> LockStatus { run.status(at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    run.would(command, id: UUID(), at: now)
  }
  /// The app asks the real one on another thread.
  let isSlow = Mutex(false)
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if isSlow.withLock({ $0 }) { try? await Task.sleep(for: .milliseconds(20)) }
    let answer = turn.withLock { _ in run.wake(.app, command, id: UUID(), at: now)?.answer }
    return answer ?? .refused(.readOnly, status(at: now))
  }
  private var book: LockBook {
    if case .book(let book, _) = lock.peek() { book } else { LockBook() }
  }
  func nights() -> [NightRecord] { book.nights }
  func usual() -> UsualHours? { book.usual }
  func rules() -> NightRules { book.rules }
  func daytime() -> [DaytimeLock] { book.daytime }
  func places() -> [SavedPlace] { book.places }
  func openEverything() { run.openAll() }
}
