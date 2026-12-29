import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// A way out used while the lock's book can't be read or written. It lasts as long as always, and no
/// longer, whatever can be read after it.
struct WayOutUnreadTests {
  enum Trouble: CaseIterable { case unreadable, noFolder, full }

  private func locked() throws -> Lived {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 1) + 17)
    #expect(lived.isShut)
    return lived
  }
  private func begin(_ trouble: Trouble, _ lived: Lived) {
    switch trouble {
    case .unreadable: lived.phone.saved = .unreadable
    case .noFolder: lived.phone.saved = .nowhere
    case .full: lived.phone.canWrite = false
    }
  }
  private func end(_ lived: Lived) { (lived.phone.saved, lived.phone.canWrite) = (.book, true) }

  @Test(arguments: Trouble.allCases, [5.0, 200, 299]) func urgentLastsFiveMinutes(
    trouble: Trouble, readAfter: Double
  ) throws {
    let lived = try locked()
    let tap = lived.now
    begin(trouble, lived)
    #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil && !lived.isShut)
    lived.now = tap + readAfter
    end(lived)
    lived.ask(nil)
    #expect(!lived.isShut && lived.broken() == nil)
    #expect(lived.status.state == .unlocked(.urgent, locksAgain: tap + 300))
    #expect(lived.book.note?.urgent == 1)
    lived.use(to: tap + 299)
    #expect(!lived.isShut)
    lived.use(to: tap + 361)
    #expect(lived.isShut && lived.broken() == nil)
    #expect(lived.phone.timers.keys.contains(LockBook.middayName))
    #expect(!lived.phone.timers.keys.contains { $0.hasPrefix(LockBook.wayOutName) })
  }

  /// iPhone takes no timer either, so its name can't say it. What's beside the book does.
  @Test(arguments: [5.0, 299, 301]) func withNoTimerEither(readAfter: Double) throws {
    let lived = try locked()
    let tap = lived.now
    let before = Set(lived.phone.timers.keys)
    lived.phone.saved = .unreadable
    lived.phone.refuses = { _ in true }
    lived.send(.unlock(.urgent), .tap)
    #expect(before.subtracting(lived.phone.timers.keys).subtracting([LockBook.middayName]).isEmpty)
    lived.phone.refuses = { _ in false }
    lived.now = tap + readAfter
    lived.phone.saved = .book
    lived.ask(nil)
    #expect(lived.isShut == (readAfter > 300) && lived.broken() == nil)
    #expect(lived.phone.spare?.wayOut == nil, "said once, and then it's in the book")
    #expect(lived.phone.timers.keys.contains(LockBook.middayName))
    lived.use(to: tap + 361)
    #expect(lived.isShut && lived.book.note?.urgent == 1)
  }

  /// Tapped again with the first one still open. It gets its whole time too.
  @Test(arguments: [true, false]) func againWhileOpen(couldReadTheFirst: Bool) throws {
    let lived = try locked()
    if !couldReadTheFirst { lived.phone.saved = .unreadable }
    lived.send(.unlock(.urgent), .tap)
    lived.now += 240
    lived.phone.saved = .unreadable
    let tap = lived.now
    #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil)
    lived.phone.saved = .book
    lived.use(to: tap + 299)
    #expect(!lived.isShut && lived.broken() == nil)
    lived.use(to: tap + 361)
    #expect(lived.isShut)
  }

  /// A call for help has its hour, and afterwards nothing says there was one.
  @Test(arguments: Trouble.allCases, [false, true]) func helpLastsAnHour(
    trouble: Trouble, refused: Bool
  ) throws {
    let lived = try locked()
    let tap = lived.now
    begin(trouble, lived)
    lived.phone.refuses = { _ in refused }
    #expect(lived.send(.unlockForHelp)?.refusal == nil && !lived.isShut)
    lived.phone.refuses = { _ in false }
    lived.now += 5
    end(lived)
    lived.ask(nil)
    // With the folder gone or full and no timer, there's nowhere left to say it.
    guard !refused || trouble == .unreadable else { return }
    #expect(!lived.isShut)
    lived.use(to: tap + 3599)
    #expect(!lived.isShut)
    lived.use(to: tap + 3661)
    #expect(lived.isShut && lived.broken() == nil && lived.book.wayOuts.isEmpty)
    #expect(lived.book.note?.urgent == 0 && lived.book.note?.unlockedAt.isEmpty == true)
    #expect(lived.phone.spare?.wayOut == nil)
  }

  /// Nothing was locked, and nothing is left behind for a lock that isn't there.
  @Test func withNothingLockedNothingIsLeft() throws {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    for command in [LockCommand.unlock(.urgent), .unlockForHelp] { lived.send(command, .tap) }
    #expect(lived.phone.timers.isEmpty && lived.phone.spare == nil)
  }

  // MARK: The menu's second line

  @Test func theLineIsTakenOnceAndNotForLong() throws {
    let lived = Lived(onIPhone: true)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    let files = LockFiles(disk: phone)
    try lived.go(8, 3)
    #expect(!files.takeLine(at: lived.now))
    files.leaveLine(at: lived.now)
    #expect(files.takeLine(at: lived.now + 20) && !files.takeLine(at: lived.now + 20))
    for late in [LockNumbers.lineLasts + 2, -LockNumbers.lineLasts - 2] {
      files.leaveLine(at: lived.now)
      #expect(!files.takeLine(at: lived.now + late))
      #expect(phone.files[LockFiles.line] == nil)
    }
    files.leaveLine(at: lived.now)
    #expect(files.forget() && phone.files.isEmpty)
  }
}
