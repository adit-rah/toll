import Foundation
import SavedFiles
import SleepRecord

/// The zones seen, on the list of what's kept as `zones.json`. The file's being there also says that
/// someone chose to have Health read, so "Delete everything" takes the choice with it.
enum ZoneFile {
  /// Nil until someone has chosen, and while the file can't be read, so that no night is placed by
  /// guesswork. `choosing` is someone choosing now.
  static func saw(
    _ zone: String, at now: Date, in kept: URL, choosing: Bool = false, files: any Filing
  ) -> ZoneLog? {
    guard let store = files.open(.zones, in: kept, format: Format<ZoneLog>()) else { return nil }
    let mayBegin: Bool
    switch store.read() {
    case .shut, .newer: return nil
    case .nothing: mayBegin = choosing
    // Still chosen: it's begun again.
    case .unreadable: mayBegin = true
    case .value, .part: mayBegin = false
    }
    var seen: ZoneLog?
    // In one go, so that a file deleted meanwhile isn't written back.
    _ = store.change { held in
      guard var log = held ?? (mayBegin ? ZoneLog() : nil) else { return }
      log.saw(zone, at: now)
      held = log
      seen = log
    }
    return seen
  }
}
