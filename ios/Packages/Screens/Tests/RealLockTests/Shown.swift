import Foundation
import Pages
import Promises
import StandIns
import Words

@testable import HomePages
@testable import LockRules
@testable import LockSettingsPages

/// The pages, as the app shows them over the real lock on a made-up phone.
extension Lived {
  var shown: Snapshot {
    Snapshot(
      now: now, calendar: calendar, lock: status, usual: book.usual, rules: book.rules,
      daytime: book.daytime, nights: book.nights, sky: .toronto,
      allowed: [.screenTime: phone.access == .allowed], would: would)
  }
  /// Asks a copy of the phone, so nothing here changes.
  var would: @Sendable (LockCommand) -> LockAnswer {
    nonisolated(unsafe) let copy = Lived(copying: self)
    return { command in
      Lived(copying: copy).ask(command) ?? .refused(.readOnly, copy.status)
    }
  }
  var home: Page { Home.page(.tonight, Home.State(), shown) }
  func sheet(_ id: PageID) -> Page { TonightSheets.page(id, .init(), shown) }
  func settings(_ id: PageID) -> Page { LockSettings.page(id, .init(), shown) }

  /// Taps it on a page, and the lock carries out what the page sends.
  @discardableResult
  func tap(_ input: PageInput, on id: PageID = .tonight) -> LockAnswer.Refusal? {
    var steps: [PageStep]
    if id == .tonight {
      var state = Home.State()
      steps = Home.tap(input, on: id, &state, shown)
    } else {
      var state = TonightSheets.State()
      steps = TonightSheets.tap(input, on: id, &state, shown)
    }
    for case .send(.lock(let command)) in steps {
      if let no = send(command)?.refusal { return no }
    }
    return nil
  }
}

extension Page {
  /// Everything on it, as read.
  var all: String {
    let big = headline.map { [$0.above, $0.value, $0.below ?? ""] } ?? []
    let choices = parts.flatMap { part -> [String] in
      if case .choices(_, let some, _, _) = part {
        some.flatMap { [$0.name.text.plain, $0.detail?.text.plain ?? ""] }
      } else {
        []
      }
    }
    let cards = parts.flatMap { part -> [String] in
      if case .card(let card) = part {
        [card.title.text.plain, card.detail?.text.plain ?? ""]
      } else {
        []
      }
    }
    let details = rows.flatMap { [$0.detail?.text.plain ?? ""] }
    let said: [String] = [title?.text.plain ?? "", lead?.text.plain ?? ""]
    return (said + big + rowLines + details + choices + cards + texts + buttons)
      .filter { !$0.isEmpty }.joined(separator: " / ")
  }
}
