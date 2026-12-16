import Foundation
import TollCore
import TollData
import TollScreenTime

/// Leftovers from Toll, and what a block migrated from step 2 lacks.
extension AppModel {
  /// Decisions D28: an upgrade from Toll must not keep Toll's shields, schedules or data.
  nonisolated static func clearTollLeftovers() {
    TollLeftovers.clear()
    Keychain().removeTollItems()
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
    for folder in support {
      for name in ["toll.sqlite", "toll.sqlite-wal", "toll.sqlite-shm"] {
        try? FileManager.default.removeItem(at: folder.appending(path: name))
      }
    }
  }

  /// A block migrated from step 2 has no app counts: only the Screen Time adapter can open its apps.
  func countApps() {
    let uncounted = state.blocks.filter {
      $0.apps != nil && $0.appCount == 0 && $0.categoryCount == 0
    }
    guard !uncounted.isEmpty else { return }
    send(.edit, uncounted.map { .saveBlock(Blocklist.counted($0)) })
  }
}
