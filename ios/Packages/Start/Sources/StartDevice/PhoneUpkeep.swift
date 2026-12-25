#if os(iOS)
  import Foundation
  import Messages
  import PlanEngine
  import Promises
  import SavedFiles
  import Start
  import UIKit

  extension Upkeep {
    /// This iPhone's jobs, in their order. What makes room comes last, so nothing goes before the rest
    /// had its turn.
    static func onPhone(_ folders: Folders, lock: AppLock) -> Upkeep? {
      let files: [(any Reshaping)?] = [
        NightsFile(kept: folders.kept), SettingsFile(shared: folders.shared),
        SavedStore(.messages, in: folders.kept, format: Format<History>.messages),
        SavedStore(.plan, in: folders.kept, format: .plan),
      ]
      return Upkeep(
        [
          TodaysShape(files.compactMap { $0 }), Leftovers(folders: folders),
          EarlierGone(folders: folders, calendar: .autoupdatingCurrent) {
            let lock = lock.make(nil)
            return !lock.isFirstTime && lock.usual() != nil
          },
        ], kept: folders.kept)
    }
  }

  extension Format where Value == History {
    static var messages: Self { Format(new: History()) }
  }

  /// A few more seconds from iPhone when the app is left in the middle of something. Nothing depends on
  /// getting them.
  @MainActor
  final class BitLonger {
    private var id = UIBackgroundTaskIdentifier.invalid

    static func during(
      _ work: @Sendable () async -> Void, whenOver: @escaping @Sendable () async -> Void
    ) async {
      let longer = BitLonger()
      longer.id = UIApplication.shared.beginBackgroundTask(withName: "upkeep") {
        Task {
          await whenOver()
          longer.end()
        }
      }
      await work()
      longer.end()
    }

    private func end() {
      guard id != .invalid else { return }
      UIApplication.shared.endBackgroundTask(id)
      id = .invalid
    }
  }
#endif
