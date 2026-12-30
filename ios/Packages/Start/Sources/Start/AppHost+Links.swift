import Foundation
import Pages
import Promises

extension AppHost {
  /// A tap on a widget, or on an invitation's link. It may be what started the app, with no page to open it on yet.
  public func heard(link: URL) {
    if link.scheme == "widget" { linked = PageID(link.path) }
    if link.scheme == "https" { doors.invitation = link }
  }

  /// The page asked for, once there are pages. It's handed over once.
  public func takeLinked() -> PageID? {
    guard isKnown else { return nil }
    defer { linked = nil }
    return linked
  }

  /// "I can't sleep" at night. By day that line of the menu is "I need 5 minutes", which "What do you
  /// need?" has too.
  static func pageFromLockedMenu(_ lock: LockStatus) -> PageID {
    PageID(lock.isNightsOwn != false ? "cant-sleep" : "unlock")
  }

  /// Puts a part's page in `toOpen` when one is due.
  public func openWhatIsDue() {
    let now = recentLook()
    if isFromLockedMenu {
      isFromLockedMenu = false
      toOpen = Self.pageFromLockedMenu(now.lock)
      return
    }
    for part in keepers {
      guard let page = part.due(in: now) else { continue }
      toOpen = page
      return
    }
  }
}
