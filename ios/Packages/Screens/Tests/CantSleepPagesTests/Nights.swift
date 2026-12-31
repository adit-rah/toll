import Foundation
import Pages
import Promises
import StandIns

/// 1:14 am, locked, unless a test says otherwise.
func night(
  _ state: LockState? = nil, zone: String = "America/Toronto", caution: Bool = false,
  after seconds: TimeInterval = 0
) -> Snapshot {
  var person = People.losesTrack
  person.timeZone = zone
  if caution { person.situation.insert(.healthCaution) }
  var now = Snapshot.standIn(person, at: TimeOfDay(1, 14))
  if let state { now = .standIn(person, at: TimeOfDay(1, 14), state: state) }
  now.now.addTimeInterval(seconds)
  return now
}

extension Page {
  var rows: [Row] {
    parts.flatMap { part -> [Row] in
      if case .rows(let rows) = part { rows } else { [] }
    }
  }

  /// The rows' and the blocks' ids, from top to bottom.
  var choicesIDs: [String] { rows.map(\.id) + others.map(\.id) }

  /// The parts that are only words.
  var sentences: [Phrase] {
    parts.compactMap { if case .words(let words) = $0 { words } else { nil } }
  }

  /// Every word on it, and every word VoiceOver says.
  var words: [String] {
    let buttons = ([corner, main].compactMap { $0 } + others).map(\.label)
    let lines = rows.flatMap { [$0.name, $0.detail].compactMap { $0 } }
    return ([title, lead, finePrint].compactMap { $0 } + sentences + lines + buttons)
      .flatMap { [$0.text, $0.spoken ?? $0.text] }
  }
}
