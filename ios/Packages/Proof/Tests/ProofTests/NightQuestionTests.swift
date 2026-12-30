import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import Proof

/// Each page asks something at night in its own way. Only `call` may.
private enum Asks: Feature {
  static let call = PageID("call")
  static let pages =
    [call]
    + ["other", "unsaid", "onTheWay", "again", "alone", "row"].map { PageID($0) }
  struct State: Equatable {}

  static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let says = id.rawValue == "unsaid" ? "Go on" : "Call someone I know"
    return Page(
      id, .whole, wayOut: .back,
      parts: id.rawValue == "row" ? [.rows([Row("row", Phrase(says), end: .opens(nil))])] : [],
      others: [PageButton("tap", Phrase(says), .outline)])
  }

  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    switch (page.rawValue, input) {
    case ("other", .tap): [.ask(.health)]
    case ("onTheWay", .tap): [.go(call), .ask(.chooseContact)]
    case ("again", .tap): [.ask(.chooseContact)]
    case ("again", .answered): [.ask(.chooseContact)]
    case ("alone", .leftAlone): [.fade, .ask(.chooseContact)]
    case ("row", .tap("row")): [.ask(.chooseContact)]
    case ("call", .tap), ("unsaid", .tap): [.ask(.chooseContact)]
    case (_, .leftAlone): [.fade]
    default: [.back]
    }
  }
}

struct NightQuestionTests {
  private func refused(_ state: LockState) -> Set<String> {
    let now = Snapshot.standIn(at: .init(1, 30), state: state)
    let start = "\(PageRule.nothingNew.rawValue): "
    return Set(
      Robot(Asks.self, at: [now], nights: []).faults.filter { $0.hasPrefix(start) }
        .compactMap { $0.dropFirst(start.count).split(separator: ":").first.map(String.init) })
  }

  @Test func theContactListOpensOnlyFromAButtonThatSaysSo() {
    let refused = refused(.locked(Locked(since: .distantPast)))
    #expect(!refused.contains("call"))
    #expect(refused == ["other", "unsaid", "onTheWay", "again", "alone", "row"])
  }

  @Test func byDayAnyQuestionMayBeAsked() {
    #expect(refused(.open).isEmpty)
  }
}
