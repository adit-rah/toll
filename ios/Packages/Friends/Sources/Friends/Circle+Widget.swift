import Foundation
import Promises

extension Circle {
  /// What the page shows now, with the end of whatever ends by itself. Nil when it shows nobody. What
  /// a friend changed isn't in it until the page shows it: before that, it would say they were up.
  func widgetNote(at now: Date, in calendar: Calendar) -> FriendsWidgetNote? {
    var circle = self
    circle.pass(now, calendar)
    var notes: [UUID: Date] = [:]
    var goToBed: [UUID: Date] = [:]
    for person in circle.people {
      notes[person.id] = person.notes.last.flatMap {
        Hours.ends($0.note, about: $0.night, from: $0.zone, calendar)
      }
      goToBed[person.id] = person.goToBed.flatMap { Hours.goToBedEnds(taken: $0, calendar) }
    }
    let shown = circle.now(at: now, in: calendar)
    let note = FriendsWidgetNote(shown, noteUntil: notes, goToBedUntil: goToBed)
    return note.flatMap { $0.friends.isEmpty ? nil : $0 }
  }
}

extension FriendsWidgetNote {
  /// Whether someone, or something they said, is gone from the next one.
  func loses(in next: FriendsWidgetNote?) -> Bool {
    friends.contains { was in
      guard let now = next?.friends.first(where: { $0.id == was.id }) else { return true }
      return (was.note != nil && now.note == nil)
        || (was.goToBedUntil != nil && now.goToBedUntil == nil)
        || (was.saidGoodnight != nil && now.saidGoodnight == nil)
    }
  }
}
