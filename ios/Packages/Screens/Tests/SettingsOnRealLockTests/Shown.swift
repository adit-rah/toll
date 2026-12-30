import Foundation
import Pages
import Promises
import StandIns
import Words

@testable import LockRules
@testable import SettingsPages

/// The settings pages, as the app shows them over the real lock on a made-up phone.
extension Lived {
  var shown: Snapshot {
    Snapshot(
      now: now, calendar: calendar, lock: status, usual: book.usual, rules: book.rules,
      daytime: book.daytime, nights: book.nights, sky: .toronto,
      allowed: [.screenTime: phone.access == .allowed])
  }

  func change(_ id: PageID) -> Page { Changes.page(id, .init(), shown) }

  /// Taps it, and the lock carries out what the page sends.
  @discardableResult
  func tap(_ input: PageInput, on id: PageID) -> LockAnswer.Refusal? {
    var state = Changes.State()
    let steps = Changes.tap(input, on: id, &state, shown)
    for case .send(.lock(let command)) in steps {
      if let no = send(command)?.refusal { return no }
    }
    return nil
  }

  /// The first minute apps are shut, in use from now until then.
  func firstShut(before end: Date) -> Date? {
    while now < end {
      if isShut { return now }
      use(to: min(end, now + 60))
    }
    return nil
  }
}

extension Page {
  /// Everything on it, as read.
  var all: String {
    let said = [title?.text.plain ?? "", lead?.text.plain ?? ""]
    return (said + rowLines + choices.map(\.name.text.plain) + texts + buttons)
      .filter { !$0.isEmpty }.joined(separator: " / ")
  }
}
