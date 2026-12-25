import Testing
import Words

@Test(arguments: [
  ("Lock at two", WordCheck.Fault.timeAsWord),
  ("Apps lock at 11:10", .timeWithoutAmPm),
  ("Apps lock at 11:10pm", .timeWithoutAmPm),
  ("Your apps lock after 2", .bareNumber),
  ("Lock at 12 am", .twelveOClock),
  ("Free 9:30–10:30 pm", .rangeWithDash),
  ("You slept 7 h 13", .lengthWithoutMin),
  ("Six apps lock soon, then five minutes", .countAsWord),
  ("Results on the 9th", .dayAsOrdinal),
  ("Day 6", .testDayAlone),
  ("Loop’s locked", .nounIs),
  ("Goodnight! Sleep well!", .punctuation),
  ("Wait…", .punctuation),
  ("I’ll lock your apps", .appSaysI),
  ("Your apps are open", .word(say: "locked or unlocked")),
  ("Your estimate is 11:10 pm", .word(say: "lock time")),
  ("Wait till morning", .word(say: "until")),
  ("It takes 2 minutes", .word(say: "what they get, not how quick it is")),
  ("", .empty),
])
func whatIsWrong(text: String, fault: WordCheck.Fault) {
  #expect(WordCheck.faults(in: text, at: .text).contains(fault))
}

@Test(arguments: [
  "Apps will lock at 11:10\u{a0}pm, 30 minutes before.", "Apps locked until 7:00 am",
  "You slept 7 h 13 min.", "Day 6 of 10 in your coffee and lights test.",
  "Lock at midnight tonight?",
  "Tomorrow’s tasks", "You get 3 more on Monday at noon.", "Ask about CBT-I.",
  "“I wake up at 3 am and can’t get back to sleep. This started in October.”",
  "Call 1-800-799-7233, or text START to 88788. Any hour",
])
func nothingIsWrong(text: String) {
  #expect(WordCheck.faults(in: text, at: .text) == [])
}

@Test func aPersonsOwnButtonMaySayI() {
  #expect(WordCheck.faults(in: "I can’t sleep", at: .button) == [])
  #expect(WordCheck.faults(in: "I can’t sleep", at: .headline) == [.appSaysI])
}

@Test func eachPlaceHasItsOwnLength() {
  let long = String(repeating: "a", count: 45)
  #expect(WordCheck.faults(in: long, at: .headline) == [.tooLong(limit: 44, length: 45)])
  #expect(WordCheck.faults(in: long, at: .button) == [.tooLong(limit: 36, length: 45)])
  #expect(WordCheck.faults(in: long, at: .text) == [])
  #expect(
    WordCheck.faults(in: String(repeating: "a", count: 151), at: .notificationBody)
      == [.tooLong(limit: 150, length: 151)])
}

@Test func aHeadlineIsOnePart() {
  #expect(WordCheck.faults(in: "Sleep. Then lock.", at: .headline).contains(.twoPartHeadline))
}

@Test func aWidgetNeverCountsDown() {
  #expect(WordCheck.faults(in: "Apps lock in 10 minutes", at: .widget) == [.staleIfLate])
  #expect(WordCheck.faults(in: "Apps lock in 10 minutes", at: .notificationBody) == [])
}

@Test func nothingSaysWhatAFriendIsDoing() {
  #expect(WordCheck.faults(in: "Sam is asleep", at: .friend) == [.aboutFriend])
  #expect(WordCheck.faults(in: "Evening there", at: .friend) == [])
}
