import Foundation
import Promises

/// The widget's note follows the list. Whoever goes is gone from it before that's saved, so a phone that
/// dies in between shows nobody and never them. It's drawn again only when the note is another one.
extension FriendsDesk {
  struct Shelved {
    enum What: Equatable {
      /// Nobody has looked since the app started.
      case unknown
      case nothing
      case note(FriendsWidgetNote)
    }
    var what = What.unknown
    var mustDraw = false
    /// The time last given with something that was asked.
    var at: Date?
  }

  func asked(at now: Date) { held.withLock { $0.shelved.at = now } }

  /// Before `next` is saved.
  func clearShelf(before next: Circle, _ held: inout Held) {
    guard let shelf, let now = held.shelved.at else { return }
    let was: FriendsWidgetNote?
    switch held.shelved.what {
    case .unknown: was = held.circle.widgetNote(at: now, in: calendar())
    case .nothing: return
    case .note(let note): was = note
    }
    guard let was, was.loses(in: next.widgetNote(at: now, in: calendar())) else { return }
    held.shelved.what = shelf.clear() ? .nothing : .unknown
    held.shelved.mustDraw = true
  }

  /// After every change, and each time the app looks again.
  func fillShelf(_ held: inout Held) {
    guard let shelf, let now = held.shelved.at else { return }
    let note = held.isReadable ? held.circle.widgetNote(at: now, in: calendar()) : nil
    let wanted = note.map(Shelved.What.note) ?? .nothing
    if wanted != held.shelved.what {
      if let note, shelf.leave(note) {
        held.shelved.what = wanted
      } else {
        held.shelved.what = shelf.clear() ? .nothing : .unknown
      }
      held.shelved.mustDraw = true
    }
    if held.shelved.mustDraw { shelf.drawAgain() }
    held.shelved.mustDraw = false
  }
}
