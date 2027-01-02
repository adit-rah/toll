/// What was looked at one by one and says nothing about anyone. Before adding an id, ask what someone
/// reading "page <id>, 3:12 am" would learn about the person: their health, faith, family, work or
/// nights. If it's anything, leave it out.
extension Quiet {
  /// Pages everyone can come to, whatever their life is like.
  static let pages: Set<String> = [
    "about", "add-free-time", "alarm-another-time", "alarm-set", "alarm-time", "all-we-get",
    "always-open", "ask-about", "ask-as-far", "ask-change", "ask-coffee", "ask-invite",
    "ask-kept", "ask-leave-open", "ask-leaving", "ask-outside", "ask-saturday", "ask-sooner",
    "ask-unlocks",
    "ask-talk", "calendar-ask", "can-use", "change-dimLights",
    "change-goOutside", "change-lastCoffee",
    "change-reminder", "change-tomorrowsTasks", "day-28", "daytime-lock",
    "delete-everything", "deleting", "didnt-open", "edit-home",
    "end-early-lock", "facts-from", "free-gap", "free-time", "free-time-spent", "freeWindow",
    "friend", "friend-more", "friend-name", "friend-options", "friend-sent",
    "friends", "friends-off", "friends-settings", "friendsFull",
    "gap-timer", "give-window", "go-to-bed", "goodnight", "how-sleep-works", "hung", "invite",
    "joining", "just-the-lock", "known", "leaving-weekdays", "leaving-weekends",
    "lend-window", "light-out-time", "lock-later", "lock-later-time", "lock-now",
    "lock-times", "lock-when-charging", "lock-when-sleeping", "locked-apps", "money", "month",
    "night-lock", "notifications", "offer", "other-ways", "pause", "paused-open",
    "plan-so-far", "say-goodnight", "settings", "setup", "setup-apps", "setup-bed",
    "setup-found", "setup-keeps-up", "setup-lock-day", "setup-lock-days", "setup-lock-times",
    "setup-no-access", "setup-offers", "setup-plan", "setup-sleep", "setup-started", "setup-times",
    "setup-weekends", "setup-when", "setup-widget", "setup-widget-steps", "setup-window", "shareWindow",
    "skip-tonight", "sleep", "snag", "something-changed", "sunday", "sunday-done",
    "sunday-next", "sunday-unlocks", "sunday-week", "task-time", "tasks", "tasks-ask", "tasks-list",
    "tell-us", "test-choose",
    "test-ended", "test-invitation", "test-keep", "test-more", "test-nights", "test-ready",
    "test-running", "test-start", "test-today", "tests", "tonight", "tonight-why", "turn-in",
    "turn-in-ask", "turned-in", "unlock", "unlock-none-left", "unlock-wait", "unlocked",
    "unlocks", "voice-names", "week-12", "weekend-times", "what-happened", "where-today-went",
    "who-shows-first", "why-alarm", "why-dimLights", "why-freeTime", "why-goOutside",
    "why-lastCoffee", "why-lock", "why-reminder", "why-tomorrowsTasks", "why-unlock",
    "window-given", "window-lent", "windows", "work-calendar", "worked-out", "your-mornings",
    "your-plan", "yourWindow",
  ]

  /// Buttons, rows and fields on those pages.
  static let controls: Set<String> = [
    "about", "access", "add", "add-free", "add-widget", "after", "after-all", "again", "alarm",
    "allow",
    "always-open", "any", "app", "apps", "ask", "ask-me", "back", "bed", "bed-set", "before",
    "begin", "black", "both", "by-hand", "calendar", "cancel", "change", "change-day",
    "changed", "charging", "choose", "choose-apps", "choose-open", "choose-times", "close",
    "close-day", "coffee", "control", "copy", "day", "days", "delete", "delete-all",
    "deleting", "differ", "differs", "dimLights", "done", "dont", "drag", "earlier", "edit",
    "else", "end", "end-early", "end-free", "ends", "facts", "film", "find", "first-window", "five", "fix",
    "frame", "free-time", "fresh", "friends", "give", "go-on", "goToBed", "goodMorning",
    "goodnight", "hang", "hang-gift", "hang-lent", "hear", "here", "home", "home-screen",
    "hour", "how", "how-it-stands", "how-sleep-works", "im-up", "in-a-week", "invite", "just-lock", "keep",
    "keep-apps", "keep-friends", "keep-locking", "keep-mine", "keep-tasks", "keeps", "kind",
    "last-coffee", "later", "later-or-skip", "lend", "lend-it", "less", "let-back", "link",
    "lock", "lock-now", "lock-only", "lock-then", "locking", "look", "make", "may-tell",
    "mine", "money", "month", "monthly", "more", "morning", "mornings", "name", "need",
    "never", "new", "next", "no", "no-calendar", "no-lock", "no-reminder", "no-thanks",
    "normal", "not-back", "not-now", "not-tonight", "not-yet", "notNow", "notifications",
    "off", "offered", "ok", "on", "open", "opened", "options", "order", "other", "other-ways", "others",
    "outside", "pick", "picked", "picture", "pin", "plan", "play", "privacy", "question",
    "quiet", "read", "read-plan", "ready", "refused", "remind", "reminder", "restore",
    "retry", "reviews", "right", "running", "same", "saturday", "save", "save-gift",
    "save-hour", "save-name", "say", "second", "see", "seen", "send", "set", "set-up",
    "settings", "setup", "shape", "share", "share-window", "show-me", "siri", "skip",
    "skip-now", "sky", "sleep-help", "sleeping", "sooner", "sources", "start", "starts",
    "step", "stop", "take-out", "talk", "task", "tasks", "tell", "tell-us", "terms", "tests",
    "time", "times", "today", "tomorrow", "tomorrowsTasks", "tonight", "topic", "touch",
    "transit", "try-again", "turn-in", "turn-off", "type", "undo", "unlock", "unlocks", "up",
    "urgent", "us", "us-text", "use", "use-both", "use-found", "usual", "version", "vibrate",
    "view", "voice", "wake-up", "watch", "way", "week", "week-dont-wait", "week-ok",
    "weekday", "weekdays", "weekend", "weekends", "weekly", "which", "whole-plan", "why",
    "window", "windows", "wish", "wish-all", "words", "worked-out", "write", "yes", "zone",
  ]

  /// The part and the command, as `id(_:)` puts them.
  static let commands: Set<String> = [
    "answer", "evening.addFreeTime", "evening.askAboutFreeTime", "evening.deleteTask",
    "evening.endFreeTime", "evening.forgetFreeTime", "evening.freeTimeWas",
    "evening.iWentOutside", "evening.keepForTomorrow", "evening.remind", "evening.saveTask",
    "evening.setFreeTime", "evening.stopAskingAboutFreeTime", "evening.tick",
    "friends.acceptInvitation", "friends.answerTurnIn", "friends.askToTurnIn",
    "friends.begin", "friends.choseWindow", "friends.doneWithGoToBed", "friends.doneWithLink",
    "friends.doneWithPresent", "friends.doneWithTurnIn", "friends.endInvitation",
    "friends.give", "friends.goOutAt", "friends.invite", "friends.keep", "friends.lend",
    "friends.letBack", "friends.mayTell", "friends.mayTellMeToGoToBed", "friends.nameThem",
    "friends.openLink", "friends.pin", "friends.sawHung", "friends.sayGoodnight",
    "friends.send", "friends.setLook", "friends.shareTimeZone", "friends.showFirst",
    "friends.startFresh", "friends.turnOff", "friends.useHere", "lock.choose",
    "lock.deleteDaytime", "lock.deleteEverything", "lock.deletePlace", "lock.endEarlyLock",
    "lock.imUp", "lock.keepLocked", "lock.lockAgain", "lock.lockLater", "lock.lockNow",
    "lock.pause", "lock.refresh", "lock.resume", "lock.saveDaytime", "lock.savePlace",
    "lock.setRules", "lock.setUsual", "lock.skipDaytimeToday", "lock.skipTonight",
    "lock.tonight", "lock.turnIn", "lock.undo", "lock.unlock", "lock.unskipDaytime",
    "lock.useUsualTonight", "open", "own.app", "own.calendarDeclined", "own.calendarSaid",
    "own.keptTimes", "own.leaving", "own.lock-feel", "own.places", "own.settings", "own.setup",
    "own.sunday", "own.trouble", "own.voice", "plan.add", "plan.answer", "plan.calendarWeek",
    "plan.dontWait", "plan.forget", "plan.forgetEverything", "plan.lockTimes", "plan.remove",
    "plan.restored", "plan.set", "plan.setLine", "plan.startOver", "plan.told", "plan.undo",
    "plan.usualTimes", "turn", "window.buy", "window.choseFree", "window.movingDetails",
    "window.restore", "window.setSky", "window.tryTonight", "window.use",
  ]

  /// Kinds of what the share sheet is given.
  static let shared: Set<String> = [
    "file", "invitation", "report", "window",
  ]

  /// iPhone's own questions.
  static let system: Set<String> = [
    "alarms", "calendar", "chooseAlwaysOpen", "chooseApps", "chooseContact", "health",
    "location", "microphone", "notifications", "pay", "reminders", "screenTime", "speech",
    "systemSettings", "widgetGallery",
  ]

  /// Files on the one list. One about health, a bad night or travel isn't here.
  static let files: Set<String> = [
    "alarm.json", "all-nights.json", "calendar.json", "choices.json", "day.json",
    "erasing-ready.json", "erasing.json", "evening.json", "friends-widget.json",
    "friends.json", "kept-times.json", "leaving.json", "lock-beside.json",
    "lock-line", "lock-looking", "lock-out", "lock-spare.json", "lock.aside-", "lock.json",
    "messages.json",
    "night.json", "opening", "phone-test-probe", "phone-test.txt", "phone-test/",
    "phone-test/entries.txt", "plan.json", "settings.json", "setup.json", "start.json",
    "sunday.json", "told.json", "trials.json", "upkeep.json", "waiting-alarm.json",
    "waiting-calendar.json", "waiting-choices.json", "waiting-day.json",
    "waiting-evening.json", "waiting-kept-times.json",
    "waiting-leaving.json", "waiting-messages.json", "waiting-night.json",
    "waiting-plan.json", "waiting-setup.json", "waiting-start.json", "waiting-sunday.json",
    "waiting-trials.json", "what-happened.txt", "widget-answer.json", "widget-day.json",
  ]
}
