import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// What couldn't be read is kept for 60 days, counted from when the app first saw it there.
struct AsideTests {
  private func start() throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }
  private func file(_ number: Int) -> String { LockFiles.aside(number) }

  @Test func itGoesAfterSixtyDays() throws {
    let (lived, phone) = try start()
    phone.files[file(1)] = Data([1])
    lived.ask(nil)
    let seen = lived.now
    phone.files[file(2)] = Data([2])
    lived.now = seen + 30 * 86_400
    lived.ask(nil)
    lived.now = seen + 60 * 86_400 - 60
    lived.ask(nil)
    #expect(phone.files[file(1)] != nil)
    lived.now = seen + 60 * 86_400
    // A timer's call leaves it to the app.
    lived.ask(nil, .timer("midday", isStart: true))
    #expect(phone.files[file(1)] != nil)
    lived.ask(nil)
    #expect(phone.files[file(1)] == nil && phone.files[file(2)] != nil)
    lived.now = seen + 90 * 86_400
    lived.ask(nil)
    lived.ask(nil)
    #expect(phone.files[file(2)] == nil && lived.book.asides.isEmpty)
    #expect(lived.book.usual != nil && lived.book.nightChoice.count == 6)
  }

  /// Without room to write, nothing is removed either.
  @Test func nothingGoesWhenNothingCanBeSaved() throws {
    let (lived, phone) = try start()
    phone.files[file(1)] = Data([1])
    lived.ask(nil)
    lived.now += 61 * 86_400
    phone.canWrite = false
    lived.ask(nil)
    #expect(phone.files[file(1)] != nil)
    phone.canWrite = true
    lived.ask(nil)
    #expect(phone.files[file(1)] == nil)
  }

  /// The clock ran a year ahead when it was first seen.
  @Test func aWrongClockDoesntKeepItForAYear() throws {
    let (lived, phone) = try start()
    let now = lived.now
    phone.files[file(1)] = Data([1])
    lived.now += 365 * 86_400
    lived.ask(nil)
    lived.now = now
    lived.ask(nil)
    lived.now = now + 60 * 86_400
    lived.ask(nil)
    #expect(phone.files[file(1)] == nil)
  }

  /// The third place was taken by a newer file, which has its own 60 days.
  @Test func aNewerFileHasItsOwnSixtyDays() throws {
    let (lived, phone) = try start()
    for number in 1...3 { phone.files[file(number)] = Data([UInt8(number)]) }
    lived.ask(nil)
    lived.now += 50 * 86_400
    let text = String(decoding: try #require(phone.files[LockFiles.book]), as: UTF8.self)
    phone.files[LockFiles.book] = Data(
      text.replacing("\"usual\":{", with: "\"usual\":7,\"x\":{").utf8)
    lived.ask(nil)
    #expect(phone.files[file(3)] != Data([3]))
    lived.now += 11 * 86_400
    lived.ask(nil)
    #expect(phone.files[file(1)] == nil && phone.files[file(3)] != nil)
  }
}
