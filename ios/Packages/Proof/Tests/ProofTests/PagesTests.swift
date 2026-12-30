import Foundation
import Pages
import Promises
import Testing

@testable import Proof

extension PageID {
  fileprivate static let ask = PageID("made-up.ask")
  fileprivate static let why = PageID("made-up.why")
  fileprivate static let loop = PageID("made-up.loop")
  fileprivate static let trap = PageID("made-up.trap")
}

/// Two pages built as they should be.
private enum Right: Feature {
  static let pages: [PageID] = [.ask, .why]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }

  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
    if id == .why {
      return Page(
        .why, .list, wayOut: .back, title: Phrase("Why"),
        parts: [.words(Phrase(now.lock.isLocked ? "Apps locked" : "Not locked"))])
    }
    return Page(
      .ask, .above, wayOut: .close, title: Phrase("What do you need?"),
      parts: [.rows([Row("urgent", Phrase("It's urgent")), Row("why", Phrase("Why"))])],
      main: PageButton("keep", Phrase("Keep them locked"), .main))
  }

  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  {
    switch input {
    case .tap("why"): [.go(.why)]
    case .tap("urgent"): [.send(.lock(.unlock(.urgent))), .close]
    case .tap("keep"): [.close]
    case .leftAlone: now.lock.isNight ? [.fade] : []
    default: []
    }
  }
}

/// Every mistake the check is there to find.
private enum Wrong: Feature {
  static let pages: [PageID] = [.loop, .trap]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }

  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
    if id == .trap {
      return Page(.trap, .whole, main: PageButton("round", Phrase("Again"), .main))
    }
    var rows = [Row("a", Phrase("One")), Row("b", Phrase("Two"))]
    let day = now.calendar.component(.day, from: now.now)
    if day.isMultiple(of: 2) { rows.reverse() }
    let asks: [Part] =
      [
        .listening(Phrase("Listening")),
        .choices(
          id: "c", (1...4).map { Choice("\($0)", Phrase("Choice \($0)")) }, chosen: [], many: false),
        .rows([Row("s", Phrase("S"), end: .toggle(false))]),
      ] + (1...5).map { .button(PageButton("p\($0)", Phrase("Part \($0)"))) }
    return Page(
      .loop, .above, title: Phrase("Until 1:21 am"),
      corner: PageButton("invite", Phrase("Invite")),
      parts: [.rows(rows), .chart(Chart(.dots, marks: [], lines: [], spoken: Phrase("Nights")))]
        + asks
        + [
          .words(Phrase("Take a nap?")), .words(Phrase("Apps lock at 11:00 pm.")),
          .words(Phrase("Buy it to unlock more")),
        ],
      main: PageButton("trap", Phrase("Go"), .main),
      others: [
        PageButton("nowhere", Phrase("Nowhere"), .main), PageButton("dead", Phrase("Dead")),
        PageButton("a", Phrase("Delete"), .delete),
      ], light: .paper)
  }

  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  {
    switch input {
    case .tap("trap"), .tap("round"): [.go(.trap)]
    case .tap("nowhere"): [.go(PageID("made-up.missing"))]
    case .tap("a"): [.send(.lock(.deleteEverything))]
    default: []
    }
  }
}

/// Draws a page another feature already draws.
private enum Copy: Feature {
  static let pages: [PageID] = [.why]
  static func start(_ page: PageID, _ now: Snapshot) -> Int { 0 }
  static func page(_ id: PageID, _ state: Int, _ now: Snapshot) -> Page {
    Right.page(id, state, now)
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout Int, _ now: Snapshot)
    -> [PageStep]
  {
    Right.tap(input, on: page, &state, now)
  }
}

/// Awake at night: four outlines and no filled button is right, a filled one isn't.
private enum Awake: Feature {
  static let pages: [PageID] = [PageID("made-up.awake")]
  static func start(_ page: PageID, _ now: Snapshot) -> Bool { false }
  static func page(_ id: PageID, _ filled: Bool, _ now: Snapshot) -> Page {
    Page(
      id, .list, wayOut: .close, title: Phrase("Can't sleep?"),
      others: (1...4).map {
        PageButton("\($0)", Phrase("Try \($0)"), filled && $0 == 1 ? .main : .outline)
      }, light: .awakeAtNight)
  }
  static func tap(_ input: PageInput, on page: PageID, _ filled: inout Bool, _ now: Snapshot)
    -> [PageStep]
  {
    if input == .leftAlone { return [.fade] }
    filled = input == .tap("2") || filled
    return [.close]
  }
}

struct PagesTests {
  @Test func pagesBuiltRightPass() {
    let found = Pages.check([Right.self])
    #expect(found.isEmpty, "\(found.map(\.description).joined(separator: "\n"))")
  }

  @Test func everyPlantedMistakeIsFound() {
    let found = Set(Pages.check([Right.self, Wrong.self, Copy.self]).map(\.rule))
    #expect(Set(PageRule.allCases).subtracting(found).isEmpty, "\(found.map(\.rawValue))")
  }

  @Test func aPageForSomeoneAwakeHasNoFilledButton() {
    let found = Pages.check([Awake.self])
    #expect(found.map(\.rule) == [.oneMainButton])
  }
}
