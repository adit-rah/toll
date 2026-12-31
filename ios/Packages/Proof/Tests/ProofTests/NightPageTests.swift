import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import Proof

private let night = Snapshot.standIn(at: .init(1, 30), state: .locked(Locked(since: .distantPast)))

private func faults(
  _ parts: [Part] = [], others: [PageButton] = [], main: PageButton? = nil,
  wayOut: Page.WayOut? = .close, title: String = "Locked", light: Page.Light = .usual,
  finePrint: String? = nil
) -> [PageRule] {
  let page = Page(
    PageID("made-up.night"), .list, wayOut: wayOut, title: Phrase(title), parts: parts, main: main,
    others: others, light: light, finePrint: finePrint.map { Phrase($0) })
  return look(page, night).map(\.0)
}

private func choices(_ count: Int, many: Bool = false) -> Part {
  let some = (0..<count).map { Choice("\($0)", Phrase("Choice \($0)")) }
  return .choices(id: "c", some, chosen: [], many: many)
}

/// What a page may hold for someone half asleep.
struct NightPageTests {
  private let keep = PageButton("keep", Phrase("Keep them locked"), .main)

  @Test func threeChoicesAndAWayToKeepThemLockedPass() {
    #expect(faults([choices(3)], main: keep) == [])
    #expect(
      faults([.steps([Phrase("Sit somewhere dim.")]), .bullets([Phrase("No alarms")])]) == [])
  }

  @Test func whatAsksForWorkOrIsNewStaysOut() {
    let look = WindowLook(window: .openSea, shape: .round, frame: .blue)
    let parts: [Part] = [
      .timePicker(id: "t", name: Phrase("Wake"), value: TimeOfDay(7, 0)),
      .dayPicker(id: "d", name: Phrase("Day"), value: night.now, from: night.now),
      .listening(Phrase("Listening")), .progress(done: 3, of: 7, spoken: Phrase("3 of 7")),
      .shapes(id: "s", [Choice("arch", Phrase("Arch"))], chosen: .arch),
      .frameColors(id: "c", [FrameColor(.red, Phrase("Red"))], chosen: .red),
      .linkPreview(
        FriendWindow(look: look, hour: .evening, lightIsOn: true), title: Phrase("T"),
        detail: Phrase("D")),
      .group(Phrase("G"), [Row("r", Phrase("R"), end: .toggle(true))]),
      .rows([Row("s", Phrase("S"), end: .toggle(false))]), .steppers([]),
      choices(4), choices(2, many: true),
    ]
    for part in parts { #expect(faults([part]).count == 1, "\(part)") }
  }

  @Test(arguments: [
    "Unlocked until 1:21 am.", "Unlocked until 1 am.", "Apps lock again at midnight.",
    "Back at noon.", "Until 1 a.m.",
  ])
  func aTimeToWorkOutIsAFault(said: String) {
    #expect(faults([.words(Phrase(said))]) == [.noClocks])
    #expect(faults(finePrint: said) == [.noClocks])
  }

  @Test func theLocksOwnTimesAreFine() throws {
    let unlock = try #require(night.lock.span?.unlock)
    let time = night.calendar.dateComponents([.hour, .minute], from: unlock)
    let minute = String(format: "%02d", time.minute ?? 0)
    let said = "It unlocks at \((time.hour ?? 0) % 12):\(minute) am."
    #expect(faults([.words(Phrase(said))]) == [], "\(said)")
  }

  @Test func aWhitePageIsAFault() {
    #expect(faults(light: .paper) == [.noWhitePage])
  }

  @Test func buttonsWrittenAsPartsAreCounted() {
    let many = (1...8).map { Part.button(PageButton("\($0)", Phrase("Choice \($0)"), .quiet)) }
    #expect(faults(many) == [.fewButtons])
    let filled = Part.button(PageButton("f", Phrase("Go"), .main))
    #expect(faults([filled], main: keep) == [.oneMainButton])
  }

  /// One white button, wherever it stands: under the sentence it answers, or at the bottom.
  @Test func oneWhiteButtonAmongThePartsIsRightAndTwoAreNot() {
    let call = Part.button(PageButton("c", Phrase("Call"), .main))
    let other = Part.button(PageButton("o", Phrase("Go"), .main))
    #expect(faults([call]).isEmpty)
    #expect(faults([call, other]) == [.oneMainButton])
    #expect(
      faults([.pair(PageButton("a", Phrase("A"), .main), PageButton("b", Phrase("B"), .main))])
        == [.oneMainButton])
  }

  @Test func aFilledButtonForSomeoneAwakeAndNoWayToLeaveAreFaults() {
    #expect(faults(main: keep, light: .awakeAtNight) == [.oneMainButton])
    #expect(faults(wayOut: nil) == [.wayOut])
    let delete = Part.button(PageButton("d", Phrase("Delete"), .delete))
    #expect(faults([delete]) == [.noCostlyTap])
  }
}
