import Foundation
import Promises
import Words

/// What the daytime locks' pages say.
extension LockSettingsWords {
  func at(_ place: String) -> String { "at \(place)" }
  var newLock: Phrase { "New lock".phrase }
  func lockNamed(_ name: String) -> Phrase { "\(name) lock".phrase }
  var lockName: Phrase { "Name".phrase }
  var days: Phrase { "Days".phrase }
  var hours: Phrase { "Hours".phrase }
  var place: Phrase { "Place".phrase }
  var everyDay: Phrase { "Every day".phrase }
  var weekends: Phrase { "Weekends".phrase }
  var noDays: Phrase { "None".phrase }
  var anywhere: Phrase { "Anywhere".phrase }
  var saveLock: Phrase { "Save lock".phrase }
  var deleteLock: Phrase { "Delete this lock".phrase }
  var skipToday: Phrase { "Skip today".phrase }
  var dontSkipToday: Phrase { "Don’t skip today".phrase }
  var lockAfterAll: Phrase { "Don’t skip, and lock now".phrase }
  var from: Phrase { "From".phrase }
  var until: Phrase { "Until".phrase }
  var skippedToday: Phrase { "Skipped today".phrase }

  var changeThisAfterUnlock: Phrase { "You can change this after apps unlock.".phrase }
  var changesWait: Phrase { "Your changes start after it unlocks.".phrase }
  var meetsNight: Phrase {
    "Where it meets the night, apps would stay locked until both end.".phrase
  }
  func meets(_ other: String) -> Phrase {
    "Where it meets \(other), apps would stay locked until both end.".phrase
  }
  var needsName: Phrase { "Give it a name.".phrase }
  var needsDay: Phrase { "Choose at least one day.".phrase }
  var needsLonger: Phrase { "A lock needs 15 minutes or more.".phrase }
  var placeNotAllowed: Phrase {
    "Without your location, this locks wherever you are.".phrase
  }
  var notThere: Phrase { "You’re not there, so it won’t lock now.".phrase }

  var namePlace: Phrase { "Name this place".phrase }
  var useHere: Phrase { "Use where I am now".phrase }
  var openSettings: Phrase { "Open Settings".phrase }
  func wasDeleted(_ name: String) -> Phrase { "\(name) was deleted.".phrase }
  var undo: Phrase { "Undo".phrase }

  func tooManyTimes(_ count: Int) -> Phrase {
    "You can keep \(count) different lock times.".phrase
  }
  var changeOneToAdd: Phrase { "Change one or delete one to add this.".phrase }
  var seeMyLocks: Phrase { "See my locks".phrase }

  var dayLockLines: [Line] {
    let headlines = [newLock, lockNamed("Study"), tooManyTimes(3)]
    let buttons = [
      saveLock, deleteLock, skipToday, dontSkipToday, lockAfterAll, useHere, openSettings,
      seeMyLocks,
    ]
    let texts = [
      changeThisAfterUnlock, changesWait, meetsNight, meets("Study"), needsName,
      needsDay, needsLonger, placeNotAllowed, notThere, wasDeleted("Study"), changeOneToAdd,
    ]
    let labels = [
      lockName, days, hours, place, everyDay, weekends, noDays, anywhere, from, until,
      skippedToday, namePlace, undo,
    ]
    return headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + texts.map { Line($0, .text) } + labels.map { Line($0, .label) }
  }
}
