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
    static func onPhone(_ folders: Folders, files: any Filing, lock: AppLock) -> Upkeep? {
      let disk = files.disk
      let shapes: [(any Reshaping)?] = [
        NightsFile(kept: folders.kept, files: files),
        SettingsFile(shared: folders.shared, files: files),
        SavedStore(.messages, in: folders.kept, format: Format<History>.messages, disk: disk),
        SavedStore(.plan, in: folders.kept, format: .plan, disk: disk),
      ]
      return Upkeep(
        [
          TodaysShape(shapes.compactMap { $0 }), Leftovers(folders: folders, disk: disk),
          EarlierGone(folders: folders, calendar: .autoupdatingCurrent, disk: disk) {
            let lock = lock.make(nil)
            return !lock.isFirstTime && lock.usual() != nil
          },
        ], kept: folders.kept, disk: disk)
    }
  }

  extension Format where Value == History {
    static var messages: Self { Format(new: History()) }
  }

  /// A few more seconds from iPhone when the app is left in the middle of something. Nothing depends on
  /// getting them.
  @MainActor
  public final class BitLonger {
    private var id = UIBackgroundTaskIdentifier.invalid

    public static func during(
      _ name: String = "upkeep", _ work: @Sendable () async -> Void,
      whenOver: @escaping @Sendable () async -> Void = {}
    ) async {
      let longer = BitLonger()
      longer.id = UIApplication.shared.beginBackgroundTask(withName: name) {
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
