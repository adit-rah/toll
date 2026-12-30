import Foundation
import Pages
import Promises
import Words

extension String {
  /// As read, whatever keeps a number beside its unit.
  var plain: String { replacingOccurrences(of: "\u{a0}", with: " ") }
}

extension Page {
  var rows: [Row] {
    parts.flatMap { part -> [Row] in if case .rows(let rows) = part { rows } else { [] } }
  }
  var rowLines: [String] {
    rows.map { row in
      [row.time?.text, row.name.text, row.detail?.text].compactMap { $0 }.joined(separator: " | ")
        .plain
    }
  }
  var texts: [String] {
    parts.compactMap {
      switch $0 {
      case .words(let p), .note(let p), .heading(let p): p.text.plain
      default: nil
      }
    }
  }
  var buttons: [String] {
    let inParts = parts.compactMap { if case .button(let button) = $0 { button } else { nil } }
    return ([main].compactMap { $0 } + others + inParts).map { $0.label.text }
  }
  var hasUndo: Bool { parts.contains { if case .undo = $0 { true } else { false } } }
  /// Every sentence on the page, wherever it sits.
  var everything: [String] { phrases(self) }
}

private func phrases(_ value: Any) -> [String] {
  if let phrase = value as? Phrase { return [phrase.text.plain] }
  return Mirror(reflecting: value).children.flatMap { phrases($0.value) }
}
