#if os(iOS)
  import Foundation
  import SavedFiles
  import SavedFilesDevice
  import SleepRecord

  /// The zones seen, on the list of what's kept as `zones.json`.
  enum ZoneFile {
    /// Nil while the file can't be read, so that no night is placed by guesswork.
    static func saw(_ zone: String, at now: Date) -> ZoneLog? {
      var seen = ZoneLog()
      seen.saw(zone, at: now)
      guard let folders = Folders.onPhone(isApp: true),
        let store = SavedStore<ZoneLog>(.zones, in: folders.kept)
      else { return nil }
      switch store.read() {
      case .shut, .newer: return nil
      case .value(var log), .part(var log, _):
        log.saw(zone, at: now)
        seen = log
      case .nothing, .unreadable: break
      }
      _ = store.write(seen)
      return seen
    }
  }
#endif
