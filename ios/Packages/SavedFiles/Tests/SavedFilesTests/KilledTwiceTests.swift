import Foundation
import Testing

@testable import SavedFiles

struct KilledTwiceTests {
  @Test(arguments: [false, true])
  func killedTwiceAnywhereStillFinishes(_ isFull: Bool) async throws {
    for first in [0, 1, 4, 7, 10, 12] {
      for second in [0, 1, 4, 7, 10, 12] {
        let disk = DeleteTests.full()
        if isFull { disk.set(.full) }
        let (delete, phone) = try DeleteTests.make(disk)
        phone.change { $0.dies = first }
        _ = await delete.start(at: DeleteTests.now)
        phone.change { $0.dies = second }
        _ = await delete.goOn(at: DeleteTests.now + 60)
        phone.change { $0.dies = nil }
        _ = await delete.goOn(at: DeleteTests.now + 120)
        #expect(phone.now.left.isEmpty && !phone.now.isLocked, "after \(first), \(second)")
        #expect(await delete.goOn(at: DeleteTests.now + 180) == nil, "after \(first), \(second)")
      }
    }
  }

  @Test func makingRoomIsEnoughToDelete() async throws {
    let disk = DeleteTests.full()
    try disk.remove(URL(filePath: DeleteTests.ready))
    disk.set(.full)
    let (delete, phone) = try DeleteTests.make(disk)
    #expect(!(await delete.start(at: DeleteTests.now).began))
    disk.set(.none)
    #expect(await delete.start(at: DeleteTests.now).isDone)
    #expect(disk.files.isEmpty && !phone.now.isLocked)
  }
}
