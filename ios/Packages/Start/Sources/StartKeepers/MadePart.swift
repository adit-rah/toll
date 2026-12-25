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

  public init(kept: URL?, disk: any Disk = PhoneDisk()) {
    self.kept = kept
    self.disk = disk
  }
}

/// A part the app makes by itself: one file in Parts/, named for the type. Nothing else lists it, and
/// `ios/scripts/write-found.sh` finds it there.
@MainActor public protocol MadePart: HostedPart {
  init(_ context: PartContext)
}
