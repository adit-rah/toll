import Foundation
import Promises
import SafetyCheck
import Testing

struct SafetyCheckTests {
  let check = SafetyCheck()
  let now = Date(timeIntervalSince1970: 1_798_000_000)

  private func message(
    _ topics: Set<Message.Topic>, title: String = "A line", buttons: [Message.Button] = []
  ) -> Message {
    Message(
      id: "x", rank: .plan, title: Phrase(title), buttons: buttons,
      shows: DateInterval(start: now, duration: 60), topics: topics)
  }

  private func passes(_ topic: Message.Topic, _ situation: Situation) -> Bool {
    check.check(message([topic]), for: situation, at: now) != nil
  }

  @Test func aMessageAboutNothingIsRemoved() {
    #expect(check.check(message([]), for: [], at: now) == nil)
  }

  @Test func justTheLockKeepsOnlyTheLockAndItsProblems() {
    for topic in Message.Topic.allCases {
      #expect(
        passes(topic, .justTheLock)
          == [.lockTime, .lockFault, .driving, .theyAsked].contains(topic),
        "\(topic)"
      )
    }
    #expect(check.check(message([.lockTime, .reminder]), for: .justTheLock, at: now) != nil)
    #expect(check.check(message([.lockTime, .suggestion]), for: .justTheLock, at: now) == nil)
    let both: Situation = [.justTheLock, .shifts]
    #expect(passes(.lockTime, both))
    #expect(!passes(.friends, both))
  }

  @Test func troubleSleepingSeesNoSleepTimesNapsComparisonsOrEarlierNights() {
    let gone: Set<Message.Topic> = [
      .sleepTimes, .sleepLength, .nap, .comparison, .earlierLock, .test,
    ]
    for topic in Message.Topic.allCases {
      #expect(passes(topic, .troubleSleeping) == !gone.contains(topic), "\(topic)")
    }
  }

  @Test func aHealthAnswerStopsTestsAndChanges() {
    for topic: Message.Topic in [.test, .planChange, .earlierLock] {
      #expect(!passes(topic, .healthCaution))
    }
    #expect(passes(.reminder, .healthCaution))
  }

  @Test func aNewBabyOrAHardTimeStopsSuggestionsQuestionsAndReminders() {
    for situation: Situation in [.newBaby, .hardTime] {
      for topic: Message.Topic in [.suggestion, .question, .reminder, .test] {
        #expect(!passes(topic, situation))
      }
      #expect(passes(.lockTime, situation))
      #expect(passes(.lockFault, situation))
    }
    #expect(!passes(.sleepLength, .newBaby))
  }

  @Test func otherChangesInTheirLifeHoldSuggestionsAndTests() {
    for situation: Situation in [.ill, .away, .somethingBig, .ramadan] {
      #expect(!passes(.suggestion, situation))
      #expect(!passes(.test, situation))
      #expect(passes(.reminder, situation))
    }
  }

  private func morning(_ situation: Situation) -> Message? {
    let night = message([.sleepLength], title: "You slept 4 h 10 min.")
    return check.check(night, for: situation.union(.veryShortNight), at: now)?.message
  }

  @Test func afterAVeryShortNightTheDrivingWarningComesFirst() {
    #expect(morning([])?.title.text == "If you feel sleepy, don’t drive.")
    #expect(morning([])?.detail?.text == "You slept 4 h 10 min.")
  }

  @Test(arguments: [Situation.justTheLock, .troubleSleeping, .newBaby, .hardTime, .shifts])
  func theWarningShowsToEveryone(_ situation: Situation) {
    #expect(morning(situation)?.title == SafetyCheck.drivingWarning)
  }

  @Test func theNumberStaysHiddenFromThoseWhoHideIt() {
    for situation: Situation in [.justTheLock, .troubleSleeping, .newBaby] {
      #expect(morning(situation)?.detail == nil)
    }
  }

  @Test func itsUrgentIsNeverTakenAway() {
    let urgent = Message.Button(Phrase("It’s urgent"), .lock(.unlock(.urgent)))
    let all: Situation = [.justTheLock, .troubleSleeping, .newBaby, .hardTime, .healthCaution]
    for topic: Message.Topic in [.lockTime, .sleepLength] {
      let kept = check.check(
        message([topic], buttons: [urgent]), for: all.union(.veryShortNight), at: now)
      #expect(kept?.message.buttons == [urgent])
    }
  }
}
