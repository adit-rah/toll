import Foundation
import Pages
import Promises
import Words

/// What notes for a doctor can say. A line that isn't known isn't there.
enum NoteLine: String, Sendable, CaseIterable { case fallsAsleep, lateUnlocks }

extension Health {
  static func value(of line: NoteLine, _ now: Snapshot) -> Phrase? {
    switch line {
    case .fallsAsleep:
      return now.facts.value(.asleep, at: now.now).map { Phrase(Format.time($0)) }
    case .lateUnlocks:
      let nights = now.nights.filter(\.locked).suffix(Numbers.notesNights)
      let late = nights.filter { $0.unlockedAt.contains { isLate(now.clock($0)) } }
      return late.isEmpty ? nil : words.count(late.count, of: nights.count)
    }
  }

  private static func isLate(_ time: TimeOfDay) -> Bool {
    time >= Numbers.lateUnlock && time.minutes < 720
  }

  static func notes(_ state: State, _ now: Snapshot) -> Page {
    let known = NoteLine.allCases.compactMap { line in value(of: line, now).map { (line, $0) } }
    let rows = known.map { line, value in
      Row(
        line.rawValue, words.name(of: line), detail: value,
        end: .toggle(state.included.contains(line)))
    }
    return Page(
      .doctorNotes, .list, wayOut: .back, title: words.notesTitle, lead: words.madeWith,
      parts: (rows.isEmpty ? [] : [.rows(rows)]) + [
        .heading(words.inMyWords),
        .field(id: "words", value: state.inMyWords, prompt: words.inMyWords, spoken: true),
        .note(words.turnOnToShare),
      ],
      main: PageButton("share", words.printOrSend, .main, enabled: !shared(state, now).isEmpty),
      light: .paper)
  }

  /// The lines turned on, and their own words, as they'll be read.
  static func shared(_ state: State, _ now: Snapshot) -> [String] {
    let lines = NoteLine.allCases.filter { state.included.contains($0) }.compactMap { line in
      value(of: line, now).map { "\(words.name(of: line).text): \($0.text)" }
    }
    let own = state.inMyWords.trimmingCharacters(in: .whitespacesAndNewlines)
    return lines + (own.isEmpty ? [] : [words.inMyWords.text, own])
  }

  static func changeNotes(_ input: PageInput, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    switch input {
    case .toggle(let id, let on):
      guard let line = NoteLine(rawValue: id) else { return [] }
      if on { state.included.insert(line) } else { state.included.remove(line) }
    case .type(_, let text): state.inMyWords = String(text.prefix(Numbers.longestNote))
    case .tap("share"):
      let lines = shared(state, now)
      guard !lines.isEmpty else { return [] }
      return [.share(.notes([words.notesTitle.text, words.madeWith.text] + lines))]
    default: break
    }
    return []
  }
}
