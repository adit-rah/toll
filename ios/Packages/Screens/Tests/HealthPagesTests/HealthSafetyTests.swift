import Foundation
import Promises
import Testing
import Words

@testable import HealthPages

/// Who may be offered an earlier lock, asked of the real plan.
@Suite struct HealthSafetyTests {
  @Test func nothingBeforeTheQuestionAndAnOfferAfterNone() async {
    let phone = await Phone()
    #expect(await !phone.isOfferedEarlier())
    await phone.tap("none")
    #expect(phone.steps.last == .close)
    #expect(await phone.isOfferedEarlier())
  }

  @Test(arguments: Health.Condition.allCases)
  func anyOfThemStopsItAndIsNotNamed(_ one: Health.Condition) async {
    let phone = await Phone()
    await phone.put(.choose("conditions", one.rawValue))
    #expect(phone.drawn.main?.label.text == "Continue")
    await phone.tap("some")
    #expect(phone.page == .testsOff && phone.snapshot.situation.contains(.healthCaution))
    #expect(await !phone.isOfferedEarlier())
    #expect(!"\(phone.steps)".contains(one.rawValue))
    #expect(phone.own == OwnState())
  }

  @Test func skippingStopsItToo() async {
    let phone = await Phone()
    await phone.tap("skip")
    #expect(phone.steps.last == .close && phone.snapshot.situation.contains(.healthCaution))
    #expect(await !phone.isOfferedEarlier())
  }

  /// Closed with the ×, or left with rows ticked: nobody has answered, so nothing is offered.
  @Test func closingItAnswersNothing() async {
    let phone = await Phone()
    await phone.put(.choose("conditions", "epilepsy"))
    #expect(phone.steps.isEmpty)
    phone.opens(.healthCheck)
    #expect(phone.drawn.main?.label.text == "None of these")
    #expect(await !phone.isOfferedEarlier())
  }

  @Test func anAnswerCanChangeBothWays() async {
    let phone = await Phone()
    await phone.tap("none")
    #expect(await phone.isOfferedEarlier())
    phone.opens(.healthCheck)
    await phone.put(.choose("conditions", "medicine"))
    await phone.tap("some")
    #expect(await !phone.isOfferedEarlier())
    await phone.tap("change")
    #expect(phone.page == .healthCheck)
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(!phone.snapshot.situation.contains(.healthCaution))
    #expect(await phone.isOfferedEarlier())
  }

  @Test(arguments: HealthSign.allCases)
  func anySignStopsItAndTheCheckCantTakeItBack(_ sign: HealthSign) async {
    let phone = await Phone()
    await phone.tap("none")
    phone.opens(.healthSigns)
    #expect(phone.drawn.main?.enabled == false)
    await phone.put(.choose("signs", sign.rawValue))
    await phone.tap("signs-set")
    #expect(phone.page == .seeADoctor && phone.snapshot.situation.contains(.healthCaution))
    for answer in ["none", "skip"] {
      phone.opens(.healthCheck)
      await phone.tap(answer)
      #expect(phone.snapshot.situation.contains(.healthCaution))
    }
    phone.opens(.healthCheck)
    await phone.put(.choose("conditions", "pregnant"))
    await phone.tap("some")
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(phone.snapshot.situation.contains(.healthCaution))
    #expect(await !phone.isOfferedEarlier())
  }

  /// A nap and a 10-day test are offers of their own, so each is asked about by itself.
  @Test(arguments: ["none", "some", "skip", "close"] + HealthSign.allCases.map(\.rawValue))
  func napsAndTestsWaitForAClearAnswerToo(_ answer: String) async {
    let phone = await Phone()
    #expect(phone.cards() == [])
    if let sign = HealthSign(rawValue: answer) {
      await phone.tap("none")
      #expect(phone.cards() == ["nap-before", "try-no-coffee"])
      phone.opens(.healthSigns)
      await phone.put(.choose("signs", sign.rawValue))
      await phone.tap("signs-set")
    } else {
      if answer == "some" { await phone.put(.choose("conditions", "bipolar")) }
      if answer != "close" { await phone.tap(answer) }
    }
    #expect(phone.cards() == (answer == "none" ? ["nap-before", "try-no-coffee"] : []))
  }

  @Test func aLaterAnswerStopsAndFreesThem() async {
    let phone = await Phone()
    await phone.tap("skip")
    #expect(phone.cards() == [])
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(phone.cards() == ["nap-before", "try-no-coffee"])
    phone.opens(.healthCheck)
    await phone.tap("skip")
    #expect(phone.cards() == [])
  }

  /// The other way round: a sign on top of a condition stays after the condition is taken back.
  @Test func aSignAfterAConditionStays() async {
    let phone = await Phone()
    await phone.put(.choose("conditions", "pregnant"))
    await phone.tap("some")
    phone.opens(.healthSigns)
    await phone.put(.choose("signs", "snores"))
    await phone.tap("signs-set")
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(await !phone.isOfferedEarlier())
  }

  /// Asked again, "None of these" takes the signs back, and the check still holds.
  @Test func eachQuestionTakesBackOnlyItsOwn() async {
    let phone = await Phone()
    await phone.tap("skip")
    phone.opens(.healthSigns)
    await phone.put(.choose("signs", "sleepyByDay"))
    await phone.tap("signs-set")
    #expect(phone.snapshot.facts.value(.fallsAsleepInDay, at: phone.now) == true)
    phone.opens(.healthSigns)
    await phone.tap("no-signs")
    #expect(phone.snapshot.facts.value(.fallsAsleepInDay, at: phone.now) != true)
    #expect(phone.snapshot.situation.contains(.healthCaution))
    phone.opens(.healthCheck)
    await phone.tap("none")
    #expect(!phone.snapshot.situation.contains(.healthCaution))
  }

  /// "None of these" about their nights says nothing about the check nobody has shown them.
  @Test func noSignsIsNotAClearCheck() async {
    let phone = await Phone()
    phone.opens(.healthSigns)
    await phone.tap("no-signs")
    #expect(phone.steps.last == .close && phone.own[.health]?.askedSigns == true)
    #expect(await !phone.isOfferedEarlier())
  }

  @Test func theDrivingWarningIsForWhoeverFallsAsleepByDay() async {
    for sign in HealthSign.allCases {
      let phone = await Phone()
      phone.opens(.healthSigns)
      await phone.put(.choose("signs", sign.rawValue))
      await phone.tap("signs-set")
      let warns = phone.drawn.parts == [.warning(Phrase("If you feel sleepy, don’t drive."))]
      #expect(warns == (sign == .sleepyByDay))
    }
  }

  /// Each row has its own sentence or none, and nobody reads one about a row they didn't tick.
  @Test func eachRowSaysOnlyItsOwnSentence() async {
    let words = Health.words
    let all = HealthSign.allCases.compactMap(words.said)
    for sign in HealthSign.allCases {
      let phone = await Phone()
      phone.opens(.healthSigns)
      await phone.put(.choose("signs", sign.rawValue))
      await phone.tap("signs-set")
      #expect(phone.drawn.sentences(among: all) == [words.said(sign)].compactMap { $0 })
    }
    let phone = await Phone()
    phone.opens(.healthSigns)
    for sign in HealthSign.allCases { await phone.put(.choose("signs", sign.rawValue)) }
    await phone.tap("signs-set")
    #expect(phone.drawn.sentences(among: all) == all)
    #expect(phone.drawn.parts.first == .warning(Phrase("If you feel sleepy, don’t drive.")))
  }
}

extension Page {
  fileprivate func sentences(among all: [Phrase]) -> [Phrase] {
    let shown =
      [lead].compactMap { $0 }
      + parts.compactMap { if case .words(let one) = $0 { one } else { nil } }
    return shown.filter(all.contains)
  }
}
