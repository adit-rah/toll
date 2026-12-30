import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// This lock is set up, and the one before it still holds an app shut. No timer of that one is left to say so.
struct OldShieldTests {
  static let left = ["block.0", "block.7", "sleep", "blocks"]

  /// At 1 am, and locked.
  static func night(_ old: [String] = left) throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 1))
    let phone = try #require(lived.phone as? MadeUpIPhone)
    for name in old { phone.shields[name] = AppChoice(data: Data([9]), count: 1) }
    return (lived, phone)
  }

  /// Typed out as they were released: people's iPhones hold these, whatever the code says later.
  @Test func theNamesStandAsTheyWereReleased() {
    let blocks = [
      "block.0", "block.1", "block.2", "block.3", "block.4", "block.5", "block.6", "block.7",
    ]
    #expect(OldNames.shields == blocks + ["sleep", "blocks"])
    #expect(OldNames.timers == ["w.", "s.", "t.", "door", "hold", "sleep."])
    #expect(BeginTests.old.allSatisfy(OldNames.isTimer))
  }

  /// None of this lock's own is taken for one of those, or an update would stop the timer that unlocks.
  @Test func noneOfOursIsLikeThem() throws {
    let (_, phone) = try Self.night([])
    #expect(!phone.timers.isEmpty && !phone.timers.keys.contains(where: OldNames.isTimer))
    #expect(!phone.shields.isEmpty && Set(OldNames.shields).isDisjoint(with: phone.shields.keys))
  }

  /// The lock's own way out, from a locked app's menu or a widget, ended at any call. They're out once it's looked
  /// at again.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp, .imUp])
  func theLocksOwnWayOutEndedAnywhere(_ way: LockCommand) throws {
    let (before, _) = try Self.night()
    for left in 0..<120 {
      let lived = Lived(copying: before)
      let phone = try #require(lived.phone as? MadeUpIPhone)
      phone.now = lived.now
      phone.steps = left
      lived.send(way, .tap)
      let isDone = phone.isAlive()
      phone.steps = nil
      let wasTaken = lived.book.unlock?.isOpen == true || lived.book.night == nil
      lived.ask(nil, .place)
      if wasTaken { #expect(!lived.isShut, "\(left) calls: \(phone.shields.keys.sorted())") }
      if isDone { return }
    }
    Issue.record("it never finished")
  }

  /// In the morning everything of this lock's is open, and the app they tap isn't.
  @Test func theButtonOnALockedAppOpensIt() throws {
    let (lived, phone) = try Self.night()
    lived.ask(nil, .tap)
    #expect(phone.shields["lock"] != nil)
    lived.use(to: try lived.date(8, 9))
    #expect(phone.shields["lock"] == nil && phone.oldShut)
    lived.ask(nil, .tap)
    #expect(phone.shields.isEmpty)
  }

  /// With no room for the book the mark stays, and what it says is done all the same.
  @Test func withAFullDiskTheLookAfterItOpensThemToo() throws {
    let (lived, phone) = try Self.night()
    phone.files[LockFiles.out] = Data(
      "\(LockBook.wayOutName)\(Int(lived.now.timeIntervalSince1970) + 300).1".utf8)
    phone.canWrite = false
    lived.ask(nil, .place)
    #expect(phone.shields.isEmpty)
  }

  /// With no room for its mark either, and ended at any call. The look it asked for first is all that's left of it.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func withoutAMarkItsLookOpensThem(_ way: LockCommand) throws {
    let (before, _) = try Self.night()
    for left in 0..<90 {
      let lived = Lived(copying: before)
      let phone = try #require(lived.phone as? MadeUpIPhone)
      phone.now = lived.now
      phone.canWrite = false
      phone.steps = left
      nonisolated(unsafe) let disk = phone
      _ = BareWayOut(phone, disk: { disk }).open(at: lived.now, in: lived.calendar, way)
      let isDone = phone.isAlive()
      (phone.steps, phone.canWrite) = (nil, true)
      let hasBegunOpening = phone.shields["lock"] == nil
      lived.use(to: lived.now + 150)
      if hasBegunOpening { #expect(!lived.isShut, "\(left): \(phone.shields.keys.sorted())") }
      if isDone { return }
    }
    Issue.record("it never finished")
  }
}
