import Foundation
import Pages
import Promises
import StandIns
import Words

@testable import HomePages

extension String {
  /// As read, whatever keeps a number beside its unit.
  var plain: String { replacingOccurrences(of: "\u{a0}", with: " ") }
}

extension Page {
  var headline: (above: String, value: String, below: String?)? {
    for case .bigTime(let above, let value, let below, _, _) in parts {
      return (above.text.plain, value.text.plain, below?.text.plain)
    }
    return nil
  }
  var said: String? { headline.map { "\($0.above) \($0.value)" } }
  var rows: [Row] {
    parts.flatMap { part -> [Row] in if case .rows(let rows) = part { rows } else { [] } }
  }
  var rowLines: [String] {
    rows.map { "\($0.time?.text.plain ?? "") \($0.name.text.plain)" }
  }
  var choiceIDs: [String] {
    parts.flatMap { part -> [String] in
      if case .choices(_, let some, _, _) = part { some.map(\.id) } else { [] }
    }
  }
  var buttons: [String] {
    let inParts = parts.compactMap { if case .button(let button) = $0 { button } else { nil } }
    return (inParts + [main].compactMap { $0 } + others).map { $0.label.text.plain }
  }
  var texts: [String] {
    parts.compactMap {
      switch $0 {
      case .words(let p), .note(let p), .heading(let p): p.text.plain
      case .warning(let p, _, _): p.text.plain
      case .countdown(let p, _): p.text.plain
      default: nil
      }
    }
  }
}

func home(_ now: Snapshot) -> Page { Home.page(.tonight, Home.State(), now) }

func homePage(_ now: Snapshot) -> Page { home(now) }

func sheet(_ id: PageID, _ now: Snapshot, _ state: TonightSheets.State = .init()) -> Page {
  TonightSheets.page(id, state, now)
}

/// The person in the pictures, at a time on the night in them.
func at(
  _ hour: Int, _ minute: Int = 0, _ person: Person = People.losesTrack, state: LockState? = nil
) -> Snapshot {
  .standIn(person, at: TimeOfDay(hour, minute), state: state)
}

func moment(_ hour: Int, _ minute: Int = 0) -> Date { at(hour, minute).now }

/// The same moment with the lock answering from a lock that was sent commands.
func snapshot(_ lock: StandInLock, _ now: Snapshot) -> Snapshot {
  var now = now
  now.lock = lock.status(at: now.now)
  now.usual = lock.usual()
  now.would = { [at = now.now] in lock.would($0, at: at) }
  return now
}
