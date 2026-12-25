import Foundation
// Whoever loads the lock on an iPhone gets its commands and its book with it.
@_exported import LockRules
import Promises

/// The lock on this iPhone, for the app and its extensions. Every one of them does the same thing:
/// looks at the clock, and leaves the phone as it should be.
public struct LockHere: Sendable {
  /// This iPhone's own mark, when the app knows it.
  private let phone: String?
  private let access: (@Sendable () -> Access)?

  /// For the app, which can ask iPhone about access.
  public init(phone: String?, access: @escaping @Sendable () -> Access) {
    self.phone = phone
    self.access = access
  }
  private init() { (phone, access) = (nil, nil) }

  /// All that an extension does.
  public static func look(_ wake: LockWake) { LockHere().run(wake) }

  /// At every opening of the app, and whenever it comes back to the front.
  public func look(at now: Date = Date()) async { await ask(nil, .app, at: now) }
  /// iPhone says they came to a place or left it.
  public func seen(_ places: [UUID: Bool], at now: Date = Date()) async {
    await ask(nil, .place, places, at: now)
  }

  /// Nil when the lock's files can't be used now, so nothing was done.
  @discardableResult
  public func ask(
    _ ask: LockAsk?, _ wake: LockWake = .app, _ places: [UUID: Bool] = [:], at now: Date = Date()
  ) async -> LockAnswer? {
    // It waits for whichever extension is at work, and a page mustn't.
    await Task.detached { run(wake, ask, places, at: now) }.value
  }

  /// There was a lock before this one, and this one has nothing yet. `begin` is next.
  public var isFirstTime: Bool {
    if case .earlier = lock()?.read() { true } else { false }
  }
  public func begin(with start: LockStart, at now: Date = Date()) async {
    await Task.detached {
      work { LockRun($0, in: .current).begin(with: start, id: UUID(), at: now) }
    }.value
  }

  @discardableResult
  private func run(
    _ wake: LockWake, _ ask: LockAsk? = nil, _ places: [UUID: Bool] = [:], at now: Date = Date()
  ) -> LockAnswer? {
    var answer: LockAnswer?
    work(places) { answer = LockRun($0, in: .current).wake(wake, ask, id: UUID(), at: now)?.answer }
    return answer
  }

  private func work(_ places: [UUID: Bool] = [:], _ body: (PhoneLock) -> Void) {
    guard let lock = lock(places) else { return }
    guard let folder = SharedFolder() else { return body(lock) }
    folder.alone { body(lock) }
  }

  private func lock(_ places: [UUID: Bool] = [:]) -> PhoneLock? {
    var known = PhoneLock.Known()
    known.phone = phone
    known.places = places
    known.ticks = PhoneClock.ticks()
    known.access = access?()
    #if os(iOS)
      return PhoneLock(AppleScreenTime(), SharedFolder(), in: .current, known)
    #else
      return nil
    #endif
  }

  /// As it was last written down, for a page to show.
  public var book: LockBook { SharedFolder().flatMap { LockFiles(disk: $0).peek() } ?? LockBook() }

  /// When apps unlock, for what a locked app shows. It only reads.
  public static func unlockTime(at now: Date = Date()) -> TimeOfDay? {
    let status = LockHere().status(at: now)
    guard status.isLocked, let unlock = status.span?.unlock else { return nil }
    let parts = Calendar.current.dateComponents([.hour, .minute], from: unlock)
    return parts.hour.flatMap { hour in parts.minute.map { TimeOfDay(hour, $0) } }
  }

  /// Whether iPhone says when it was restarted. Without it, only some changes of the clock are seen.
  public static var knowsRestarts: Bool { PhoneClock.boot != nil }
}

extension LockHere: LockPart {
  public func status(at now: Date) -> LockStatus { book.status(at: now, in: .current) }
  public func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await ask(.command(command), at: now) ?? .refused(.readOnly, status(at: now))
  }
  public func nights() -> [NightRecord] { book.nights }
  public func usual() -> UsualHours? { book.usual }
  public func rules() -> NightRules { book.rules }
  public func daytime() -> [DaytimeLock] { book.daytime }
  public func places() -> [SavedPlace] { book.places }
}
