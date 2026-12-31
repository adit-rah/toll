import Promises
import Words

/// What something is for, said while it's on, and what works without it.
struct CanUseWords {
  let on: Phrase
  let off: Phrase
}

struct SettingsWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let lockedApps = Phrase("Locked apps")
  let night = Phrase("Night")
  let sleepTimes = Phrase("Sleep times")
  let changed = Phrase("Something’s changed")
  let paused = Phrase("Paused")
  let window = Phrase("Window")
  let friends = Phrase("Friends and goodnights")
  let editHome = Phrase("What Tonight shows")
  let yourNights = Phrase("Your nights")
  var yours: Phrase { "Your \(name)".phrase }
  let helpAndPrivacy = Phrase("Help and privacy")
  let alarm = Phrase("Wake-up alarm")
  let lockOnly = Phrase("Lock only, no plan")
  let permissions = Phrase("Permissions")
  func version(_ number: String) -> Phrase { "Version \(number)".phrase }
  let notifications = Phrase("Notifications and questions")
  var canUse: Phrase { "What \(name) can use".phrase }
  var workedOut: Phrase { "What \(name) has worked out".phrase }
  var about: Phrase { "About \(name)".phrase }
  let nothingDeleted = Phrase("Nothing was deleted")
  let notAllDeleted = Phrase("Not everything is deleted")

  // MARK: What it can use
  let on = Phrase("On")
  let off = Phrase("Off")
  let screenTime = Phrase("Screen Time")
  let locksApps = CanUseWords(on: Phrase("Locks your apps"), off: Phrase("Your apps can’t lock"))
  let health = Phrase("Apple Health")
  func found(nights: Int) -> Phrase {
    "\(Format.nights(nights)) found. Sets your usual sleep times".phrase
  }
  let timesFromSteps = Phrase("From when your steps stop and start. Sets your usual sleep times")
  let nothingFound = Phrase("Nothing found. You can type your sleep times")
  let notificationsName = Phrase("Notifications")
  let tellsYou = CanUseWords(
    on: Phrase("Tell you if a lock fails"), off: Phrase("You won’t hear if a lock fails"))
  let alarms = Phrase("Alarms")
  func wakesYou(at time: String?) -> CanUseWords {
    CanUseWords(
      on: (time.map { "Wakes you at \($0)" } ?? "Wakes you when you ask it to").phrase,
      off: Phrase("iPhone’s own alarm still works"))
  }
  let calendar = Phrase("Calendar")
  let earlyStarts = CanUseWords(
    on: Phrase("Offers for early starts"), off: Phrase("No offers for early starts"))
  let countsWork = CanUseWords(
    on: Phrase("Counts your work hours. It never reads the titles"),
    off: Phrase("Your work hours aren’t counted"))
  let location = Phrase("Location")
  let places = CanUseWords(
    on: Phrase("Locks can work in one place only"), off: Phrase("Locks work anywhere"))
  let reminders = Phrase("Reminders")
  let addsTasks = CanUseWords(
    on: Phrase("Adds tasks you give a time to"), off: Phrase("Tasks stay here"))
  let microphone = Phrase("Microphone")
  let hearsTasks = CanUseWords(
    on: Phrase("Hears your tasks when you say them"), off: Phrase("You can type your tasks"))
  let speech = Phrase("Speech")
  let writesTasks = CanUseWords(
    on: Phrase("Turns your words into a task list"), off: Phrase("You can type your tasks"))
  let server = Phrase(
    "Notes to friends pass through our server. It can’t read them, and nothing else goes there.")
  let copyNights = Phrase("Copy of your nights in iCloud")
  /// Beside the line about our server, so neither is read as the other.
  let copyDetail = Phrase("Apple keeps it, not our server. Off erases it")
  let opensSettings = Phrase("Each one opens iPhone’s own settings.")
  var lines: [Line] {
    let uses = [
      locksApps, tellsYou, wakesYou(at: "12:05\u{a0}am"), wakesYou(at: nil), earlyStarts,
      countsWork,
      places, addsTasks, hearsTasks, writesTasks,
    ]
    let labels = [
      lockedApps, night, sleepTimes, changed, paused, window, friends, editHome, notifications,
      canUse, workedOut, about, yourNights, yours, helpAndPrivacy, alarm, lockOnly, permissions,
      version("2.0"), nothingDeleted, notAllDeleted, screenTime, health, found(nights: 1),
      found(nights: 28), timesFromSteps, nothingFound, notificationsName, alarms, calendar,
      location, reminders,
      microphone, speech, copyNights, copyDetail,
    ]
    return [canUse].map { Line($0, .headline) } + [server, opensSettings].map { Line($0, .text) }
      + labels.map { Line($0, .label) }
      + uses.flatMap { [$0.on, $0.off] }.map { Line($0, .label) }
  }
}
