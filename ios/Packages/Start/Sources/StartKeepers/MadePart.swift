import Foundation
import Promises
import SavedFiles
import Start

/// What a part may be made with.
public struct PartContext {
  /// Where this phone's own files go. Nil when it can't be had: what's kept then lasts until the app
  /// closes.
  public let kept: URL?
  public let disk: any Disk
  /// iPhone's alarms. Nil where nothing should ring, such as in a test.
  public let alarms: (any AlarmPart)?

  /// Asks iPhone to draw the widgets again. iPhone rations this.
  public let redraw: @MainActor () -> Void

  public init(
    kept: URL?, disk: any Disk = PhoneDisk(), alarms: (any AlarmPart)? = nil,
    redraw: @escaping @MainActor () -> Void = {}
  ) {
    self.redraw = redraw
    self.kept = kept
    self.disk = disk
    self.alarms = alarms
  }
}

/// A part the app makes by itself: one file in Parts/, named for the type. Nothing else lists it, and
/// `ios/scripts/write-found.sh` finds it there.
@MainActor public protocol MadePart: HostedPart {
  init(_ context: PartContext)
}
