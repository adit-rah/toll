import Foundation
import Messages
import Promises
import Testing

@testable import QuestionPages

@Suite struct AnswerBreakerTests {
  /// "Check in once a month" and "keep every Sunday" have to leave different plans.
  @Test func monthlyAndEverySundayAreNotTheSameAnswer() async {
    var left: [Data] = []
    for tap in ["monthly", "sundays"] {
      let phone = await Phone(.askKept)
      phone.asking = [.keptEightWeeks]
      await phone.put(.tap(tap))
      if case .data(let data) = phone.store.read() {
        // Keys come in no set order.
        let object = try? JSONSerialization.jsonObject(with: data)
        let sorted = object.flatMap {
          try? JSONSerialization.data(withJSONObject: $0, options: .sortedKeys)
        }
        // Each phone's history has its own ids.
        let text = String(decoding: sorted ?? data, as: UTF8.self)
          .replacing(/[0-9A-F]{8}-[0-9A-F-]{27}/, with: "id")
        left.append(Data(text.utf8))
      }
    }
    #expect(left.count == 2)
    #expect(left.first != left.last)
  }

  @Test func notNowHoldsForTheRestOfTheDay() async {
    let phone = await Phone(.askCoffee)
    await phone.put(.tap("not-now"))
    for hour in 13...20 {
      phone.at(1, hour)
      #expect(phone.asked != "ask-coffee", "\(hour):00")
    }
  }
}

@Suite struct LeavingFactTests {
  /// The morning message reads when they leave, so the answer has to reach it under its own name.
  @Test func theLeavingAnswerIsWhatTheMessagesRead() {
    var kept = LeavingKept()
    kept.weekday = TimeOfDay(8, 15)
    let at = Date(timeIntervalSinceReferenceDate: 0)
    #expect(kept.facts(asOf: at).value(.leavesHome, at: at) == TimeOfDay(8, 15))
    kept.differsEveryDay = true
    #expect(kept.facts(asOf: at).value(.leavingChanges, at: at) == true)
  }
}
