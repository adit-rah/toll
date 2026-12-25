import Foundation
import Promises
import Testing

@testable import SavedFiles

/// What someone is told at the end, for as long as it's true and they haven't read it.
struct EndingTests {
  typealias D = DeleteTests
  private static let note = "/shared/erasing.json"

  /// Another iPhone may have opened the box all along, so no wait is long enough to stop asking.
  @Test(arguments: [true, false])
  func itAsksUntilTheServerAnswers(isElsewhere: Bool) async throws {
    let (delete, phone) = try D.make(D.full())
    phone.change {
      $0.isOnline = false
      $0.isElsewhere = isElsewhere
    }
    let first = await delete.start(at: D.now)
    #expect(first.ending == .stillGoing && first.stays.contains(.erasing))
    for days in [-400.0, 97, 99, 4000] {
      delete.understood()
      #expect(await delete.goOn(at: D.now + 86_400 * days)?.ending == .stillGoing)
    }
    #expect(phone.now.boxKeys && phone.now.ownKey)
    phone.change { $0.isOnline = true }
    let last = await delete.goOn(at: D.now + 86_400 * 4001)
    #expect(last?.ending == (isElsewhere ? .heldElsewhere : .done))
    #expect(phone.now.boxKeys == isElsewhere && phone.now.ownKey == isElsewhere)
  }

  @Test func heldElsewhereIsToldUntilItsRead() async throws {
    let disk = D.full()
    let (delete, phone) = try D.make(disk)
    phone.change { $0.isElsewhere = true }
    let result = await delete.start(at: D.now)
    #expect(result.ending == .heldElsewhere && !result.isDone && result.canStartAgain)
    #expect(result.left == [.box] && result.stays == [.erasing] + Saved.waitsForBox)

    disk.put("new", at: "/shared/kept/plan.json")
    phone.change { $0.isOnline = false }
    #expect(await delete.goOn(at: D.now) == result)
    delete.understood()
    for isOnline in [false, true] {
      phone.change { $0.isOnline = isOnline }
      #expect(await delete.goOn(at: D.now) == nil)
    }
    // It's still open, so it stays written down.
    #expect(disk.files.keys.sorted() == [D.ready, Self.note, "/shared/kept/plan.json"])
    #expect(phone.now.boxKeys && phone.now.closing)
    phone.change { $0.isElsewhere = false }
    #expect(await delete.goOn(at: D.now)?.isDone == true)
    #expect(disk.files.keys.sorted() == [D.ready, "/shared/kept/plan.json"])
  }

  /// They moved Friends here after all.
  @Test func friendsSetUpHereSinceIsNeverClosed() async throws {
    let disk = D.full()
    let (delete, phone) = try D.make(disk)
    phone.change { $0.isElsewhere = true }
    _ = await delete.start(at: D.now)
    phone.change {
      $0.closing = false
      $0.isElsewhere = false
    }
    #expect(await delete.goOn(at: D.now) == nil)
    #expect(phone.now.boxKeys && phone.now.ownKey && disk.files[Self.note] == nil)
  }

  /// Friends was on here and iCloud hasn't its keys. It goes on looking, and says so once.
  @Test func withoutKeysItLooksUntilTheyCome() async throws {
    let disk = D.full()
    let (delete, phone) = try D.make(disk)
    phone.change { $0.hasNoKeys = true }
    let result = await delete.start(at: D.now)
    #expect(result.ending == .couldntCheck && result.canStartAgain && phone.now.ownKey)
    // A friend can be here without the keys, so all of it is told.
    #expect(result.stays == [.erasing] + Saved.waitsForBox)
    #expect(await delete.goOn(at: D.now + 86_400)?.ending == .couldntCheck)
    delete.understood()
    #expect(await delete.goOn(at: D.now + 86_400 * 200) == nil)
    #expect(disk.files[Self.note] != nil)
    phone.change { $0.hasNoKeys = false }
    #expect(await delete.goOn(at: D.now + 86_400 * 201)?.isDone == true)
    #expect(!phone.now.boxKeys && disk.files[Self.note] == nil)
  }

  /// Something else is left too, so there's more to say than that.
  @Test(arguments: [true, false])
  func whatIsStuckComesFirst(isElsewhere: Bool) async throws {
    let (delete, phone) = try D.make(D.full())
    phone.change {
      $0.isElsewhere = isElsewhere
      $0.hasNoKeys = !isElsewhere
      $0.stuck = [.files]
    }
    let result = await delete.start(at: D.now)
    #expect(result.ending == .stillGoing && !result.canStartAgain)
    phone.change { $0.stuck = [] }
    #expect(
      await delete.goOn(at: D.now)?.ending == (isElsewhere ? .heldElsewhere : .couldntCheck))
  }
}
