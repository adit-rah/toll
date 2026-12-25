import Foundation
import Testing

@testable import SavedFiles

/// What's tried again after someone set up again.
struct LeftoversTests {
  typealias D = DeleteTests

  /// The reminders are gone and only the box is left, but that can't be noted. Every return erases
  /// reminders again, and by now they're new ones.
  @Test(arguments: [true, false]) func remindersGoOnce(boxIsLeft: Bool) async throws {
    let disk = D.full()
    let (delete, phone) = try D.make(disk)
    phone.change {
      $0.isOnline = !boxIsLeft
      $0.stuck = [.notifications]
    }
    #expect(await delete.start(at: D.now).canStartAgain)
    phone.change { $0.stuck = [] }
    // No room for a new note, or the old one can't go.
    disk.set(.full)
    if !boxIsLeft { disk.stick(["/shared/erasing.json"]) }
    _ = await delete.goOn(at: D.now + 60)
    let before = phone.now.done.filter { $0 == Erased.notifications.rawValue }.count
    _ = await delete.goOn(at: D.now + 120)
    #expect(phone.now.done.filter { $0 == Erased.notifications.rawValue }.count == before)
  }
}
