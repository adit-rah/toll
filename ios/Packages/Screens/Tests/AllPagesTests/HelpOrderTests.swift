import CantSleepPages
import Foundation
import Pages
import Promises
import StageRules
import StandIns
import Testing

@Suite struct HelpOrderTests {
  /// Where no button calls emergency services, only the sentence says to.
  @Test(arguments: ["Europe/Paris", "Asia/Kolkata"])
  func withNoButtonForItTheSentenceComesFirstAtEverySize(zone: String) throws {
    var person = People.losesTrack
    person.timeZone = zone
    let now = Snapshot.standIn(person, at: TimeOfDay(1, 14))
    let help = PageID("help")
    let page = CantSleepFlow.page(help, CantSleepFlow.start(help, now), now)
    #expect(page.lead == nil && !page.others.contains { $0.id == "emergency" })
    for text in TextSize.allCases {
      let arranged = Arrangement.of(page, LightLevel.of(page, now), text)
      let said = Reading.page(page, arranged).map(\.label)
      let sentence = try #require(said.firstIndex { $0.contains("in danger") })
      let button = try #require(said.firstIndex(of: "Find a helpline"))
      #expect(sentence < button, "\(text)")
    }
  }

  /// The person they chose comes first, because they chose them by day for this moment. The emergency
  /// button is next. It does what the sentence says, so the sentence waits below.
  @Test(arguments: [nil, "Maya", "Maximiliana Featherstonehaugh-Cholmondeley"])
  func atTheLargestTextTheButtonsThatCallComeFirst(chosen: String?) {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(1, 14))
    now.own.callFirst = chosen.map { SomeoneToCall(name: $0, number: "5550100") }
    let help = PageID("help")
    let page = CantSleepFlow.page(help, CantSleepFlow.start(help, now), now)
    let arranged = Arrangement.of(page, LightLevel.of(page, now), .accessibility5)
    #expect(page.lead?.text.contains("in danger") == true)
    #expect(arranged.top.map(\.kind) == [.title] && arranged.pinned.isEmpty)
    #expect(arranged.anchored.starts(with: page.others.map { .part(.button($0)) }))
    #expect(arranged.anchored.suffix(2).map(\.kind) == [.lead, .fine])
    let first = chosen == nil ? ["emergency"] : ["person", "emergency"]
    #expect(page.others.map(\.id).starts(with: first))
    let seen = Drawn.wholeOnTheFirstScreen(page.others)
    #expect(seen.starts(with: first))
    #expect(chosen != nil || seen.contains("crisis-call"))
  }

  /// The name takes two lines there, never a third for its "…".
  @Test func onTheSmallestIPhoneEmergencyServicesAreWholeUnderALongName() {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(1, 14))
    now.own.callFirst = SomeoneToCall(name: "Maximiliana Featherstonehaugh", number: "5550100")
    let help = PageID("help")
    let page = CantSleepFlow.page(help, CantSleepFlow.start(help, now), now)
    #expect(Drawn.onTheSmallest(page.others, under: []).whole == ["person", "emergency"])
  }

  /// When a call can't be made, the words for it leave emergency services whole on the first screen of
  /// the smallest iPhone, at the largest text, and the next number begins there.
  @Test(arguments: ["416-555-0100 ext. B", "+44 (0)20 7946 0958", ""])
  func whatWentWrongDoesntPushTheNumbersAway(saved: String) {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(1, 14))
    now.own.justPicked = SomeoneToCall(name: "Maximiliana Featherstonehaugh", number: saved)
    let help = PageID("help")
    let notCalled = PageID("not-called")
    for input in [
      PageInput.answered(.chooseContact, true), .failed(.call("911")), .failed(.text("988")),
    ] {
      var state = CantSleepFlow.start(help, now)
      _ = CantSleepFlow.tap(input, on: help, &state, now)
      let page = CantSleepFlow.page(notCalled, state, now)
      #expect(Drawn.lines(page.title?.drawn(atLargeText: true) ?? "") <= 2)
      let words = page.parts.map {
        if case .words(let words) = $0 { words.drawn(atLargeText: true) } else { "" }
      }
      let seen = Drawn.onTheSmallest(page.others, under: words)
      #expect(seen.whole.first == "emergency", "\(words)")
      #expect(seen.begins == "crisis-call", "\(words)")
    }
  }
}

/// How tall things are at the largest text, in points, measured on pictures of this page. Pictures are
/// the proof; this notices words that grow.
private enum Drawn {
  static let firstButton = 284.0
  static let screenEnds = 812.0
  /// On the iPhone SE, with words between the title and the buttons.
  static let smallestWords = 210.0
  static let smallestEnds = 667.0
  static let lineOfWords = 65.6
  static let oneLine = 84.0
  static let anotherLine = 67.5
  static let gap = 12.0
  static let lettersInALine = 12
  static let lettersInASmallButton = 11

  static func wholeOnTheFirstScreen(_ buttons: [PageButton]) -> [String] {
    var top = firstButton
    var seen: [String] = []
    for button in buttons {
      let more = Double(lines(button.label.drawn(atLargeText: true)) - 1)
      let end = top + oneLine + anotherLine * more
      if end <= screenEnds { seen.append(button.id) }
      top = end + gap
    }
    return seen
  }

  static func onTheSmallest(
    _ buttons: [PageButton], under words: [String]
  ) -> (whole: [String], begins: String?) {
    var top = smallestWords + gap
    for sentence in words { top += lineOfWords * Double(lines(sentence)) }
    var whole: [String] = []
    for button in buttons {
      let words = button.label.drawn(atLargeText: true)
      let more = Double(lines(words, letters: lettersInASmallButton) - 1)
      let end = top + oneLine + anotherLine * more
      if end > smallestEnds { return (whole, top < smallestEnds ? button.id : nil) }
      whole.append(button.id)
      top = end + gap
    }
    return (whole, nil)
  }

  static func lines(_ words: String, letters: Int = lettersInALine) -> Int {
    var lines = 1
    var used = 0
    for word in words.split(separator: " ") {
      if used > 0, used + 1 + word.count > letters {
        lines += 1
        used = 0
      }
      used += (used > 0 ? 1 : 0) + word.count
    }
    return lines
  }
}
