import Foundation
import Promises
import SavedFiles
import Start

/// What a part may be made with.
public struct PartContext {
  /// Where this phone's own files go. Nil when it can't be had: what's kept then lasts until the app
  /// closes.
  public let kept: URL?
  /// How the part gets to its file there.
  public let files: any Filing
  /// iPhone's alarms. Nil where nothing should ring, such as in a test.
  public let alarms: (any AlarmPart)?

  public init(kept: URL?, files: any Filing, alarms: (any AlarmPart)? = nil) {
    self.kept = kept
    self.files = files
    self.alarms = alarms
  }

  public init(kept: URL?, disk: any Disk = PhoneDisk(), alarms: (any AlarmPart)? = nil) {
    self.init(kept: kept, files: PlainFiles(disk), alarms: alarms)
  }
}

/// A part the app makes by itself: one file in Parts/, named for the type. Nothing else lists it, and
/// `ios/scripts/write-found.sh` finds it there.
@MainActor public protocol MadePart: HostedPart {
  init(_ context: PartContext)
}
