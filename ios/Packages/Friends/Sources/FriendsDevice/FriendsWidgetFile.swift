import Foundation
import Friends
import Promises
import SavedFiles

#if canImport(WidgetKit) && os(iOS)
  import WidgetKit
#endif

/// The note for the Friends widget, in its file. The one before is gone before the next is written, so
/// a write that fails or is cut off leaves none, and never an old one.
public struct FriendsWidgetFile: WidgetShelf {
  private let kept: URL
  private let disk: any Disk

  public init(kept: URL, files: any Filing = PlainFiles()) {
    self.kept = kept
    self.disk = files.disk
  }

  private var url: URL { kept.appendingPathComponent("friends-widget.json") }

  public func leave(_ note: FriendsWidgetNote) -> Bool {
    guard clear(), let data = try? JSONEncoder().encode(note) else { return false }
    let saved = Saved.friendsWidget
    return (try? disk.put(data, at: url, opens: saved.opens, inBackup: saved.isInBackup)) != nil
  }

  public func clear() -> Bool { (try? disk.remove(url)) != nil }

  public func drawAgain() {
    #if canImport(WidgetKit) && os(iOS)
      WidgetCenter.shared.reloadTimelines(ofKind: FriendsWidgetNote.widget)
    #endif
  }
}
