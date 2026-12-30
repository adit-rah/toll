import Foundation

/// Every adjustable number of this package.
enum Numbers {
  /// One card or question a day, and the same card once a week.
  static let cardEveryDays = 7
  /// After these first days, only so many questions in any seven.
  static let daysBeforeWeeklyCap = 14
  static let questionsAWeek = 3
  static let pausedDaysBeforeJustLock = 14
  static let daysIllBeforeAsking = 7
  /// Two of these remove a card for good.
  static let noRemovesDays = 60
  static let halfAsOftenAfterIgnored = 5
  static let stopsAfterIgnored = 10
  /// "Send fewer" halves a kind, and said this often it stops.
  static let stopsAfterFewer = 2

  /// Notifications that asked for something and got no answer, before a quiet week.
  static let unansweredBeforeQuiet = 3
  static let quietDays = 7
  static let answerWithinHours = 24.0
  /// Two of the app's counted notifications in one slot are never closer than this, whatever a
  /// time zone or a moved lock does to the calendar day.
  static let slotGapHours = 16.0
  /// Never two at the same moment.
  static let apartMinutes = 10.0
  static let friendApartSeconds = 60.0
  static let friendsAnEvening = 3
  static let nightsAhead = 8
  static let forgetDays = 60
  static let onceDays = 36_500

  static let reminderBeforeLockMinutes = 10
  static let reviewDefault = (hour: 9, minute: 0)
  static let firstReviewNights = 5
  static let checkAfterDays = 2
  static let askAfterDays = 7
  static let giftFromHour = 9
  static let giftBeforeLockMinutes = 60

  static let lineMinutes = 10
  static let lastHourMinutes = 60
  static let cantSleepAfterLockMinutes = 60
  static let cantSleepBeforeAlarmMinutes = 90
  static let goOutsideUntilMinutes = 10
  static let warningHours = 5
  static let warningWithoutTimesHour = 5
  static let clockSlackDays = 10
  static let coffeeLineFromHour = 11
  static let shortNightMinutes = 300
  /// Short of this on weeknights, nobody is told to take less sleep at the weekend.
  static let enoughSleepMinutes = 420
  static let steadyWithinMinutes = 30
  /// "Tomorrow" can't be said later than this: a widget may draw it an hour late.
  static let sayTomorrowUntilHour = 23
  static let dayCardFromHour = 7
  static let dayCardUntilHour = 20
  static let startLeadMinutes = 60
  static let earlyByMinutes = 20
  static let reviewSkipsBeforeMonthly = 3

  static let settledNights = 14
  static let testNights = 21
  /// When a test's evening habits are said.
  static let testEveningHour = 17
  static let ranLaterNights = 5
  static let weekendLaterMinutes = 60
  static let unlockNightsAmong = 14
  static let unlockNights = 3
  static let earlyStartMostMinutes = 60

  /// Used only when nothing says when this person sleeps, so that nothing sounds late.
  static let unknownNightFromHour = 22
  static let unknownNightUntilHour = 6

  static func isUnknownNight(hour: Int) -> Bool {
    hour >= unknownNightFromHour || hour < unknownNightUntilHour
  }

  static let skipsBeforeQuiet = 3
  static let questionQuietDays = 30
  static let setupQuestionsLastDay = 5

  static let priorDone = 0.4
  static let priorWeight = 5.0
  static let costOfIgnored = 0.3
  static let curiosityDays = 14
  static let curiosity = 0.2

  // MARK: New questions

  static let nightsBeforeNewQuestion = 3
  static let daysBetweenNewQuestions = 7
  static let daysBetweenPermissions = 14
  static let noNewQuestionDays = 60
  /// The calendar waits until there's a week to have seen an early start in.
  static let nightsBeforeCalendar = 7
}
