import Foundation
import Pages
import Promises
import StandIns

@testable import SettingsPages

extension String {
  /// As read, whatever keeps a number beside its unit.
  var plain: String { replacingOccurrences(of: "\u{a0}", with: " ") }
}

extension Page {
  var rows: [Row] {
    parts.flatMap { part -> [Row] in if case .rows(let rows) = part { rows } else { [] } }
  }
  /// "You leave home / You told Dusk / 8:20 am".
  var rowLines: [String] {
    rows.map { row in
      let end: Phrase? =
        switch row.end {
        case .nothing(let value), .opens(let value): value
        case .toggle(let on): Phrase(on ? "+" : "-")
        default: nil
        }
      return [row.name, row.detail, end].compactMap { $0?.text.plain }.joined(separator: " / ")
    }
  }
  var headings: [String] {
    parts.compactMap { if case .smallHeading(let words) = $0 { words.text } else { nil } }
  }
  var bullets: [String] {
    parts.flatMap { part -> [String] in
      if case .bullets(let lines) = part { lines.map(\.text.plain) } else { [] }
    }
  }
  var choices: [Choice] {
    parts.flatMap { part -> [Choice] in
      if case .choices(_, let some, _, _) = part { some } else { [] }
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
      default: nil
      }
    }
  }
}

/// The person in the pictures, at a time on the night in them.
func at(
  _ hour: Int, _ minute: Int = 0, _ person: Person = People.losesTrack, state: LockState? = nil,
  allowed: [SystemQuestion: Bool] = [:]
) -> Snapshot {
  .standIn(person, at: TimeOfDay(hour, minute), state: state, allowed: allowed)
}

func moment(_ hour: Int, _ minute: Int = 0) -> Date { at(hour, minute).now }

func locked(_ person: Person = People.losesTrack) -> Snapshot {
  at(1, 0, person, state: .locked(Locked(since: moment(23, 10))))
}

extension Snapshot {
  /// With an alarm at the unlock time, which iPhone will ring.
  var withAlarm: Snapshot {
    var now = self
    guard let plan, let unlock = plan.line(.unlock)?.time else { return self }
    now.plan = Plan(
      lines: plan.lines + [PlanLine(.alarm, at: unlock, reason: .theyChose)], from: plan.from)
    now.allowed[.alarms] = true
    let ring = [0, 1].compactMap {
      now.night.adding($0, in: calendar).date(at: unlock, in: calendar)
    }
    .first { $0 > now.now }
    now.facts[.alarmsHeld] = Fact(
      AlarmsHeld(rings: ring.map { [$0] } ?? []), source: .told, asOf: now.now)
    return now
  }

  mutating func tell(_ answers: [PlanQuestion: [String]]) {
    own[.told] = Dictionary(uniqueKeysWithValues: answers.map { ($0.key.rawValue, $0.value) })
  }
}

extension [PageStep] {
  var asked: [SettingsCommand] {
    compactMap { step in
      guard case .send(.own(let command)) = step else { return nil }
      return command.read(as: SettingsCommand.self, for: SettingsCommand.part)
    }
  }
}
