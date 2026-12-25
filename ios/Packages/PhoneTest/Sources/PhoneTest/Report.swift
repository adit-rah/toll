import Foundation

/// The file that's shared, and the table made from it.
public enum Report {
  public static let header = "phone-test 1"

  public static func file(_ entries: [Entry]) -> String {
    ([header] + entries.map(\.line)).joined(separator: "\n") + "\n"
  }

  /// Markdown, with the phone it was run on above it.
  public static func table(_ text: String) -> String {
    let entries = Entry.all(in: text)
    let phones = entries.filter { $0.kind == "phone" }.map { entry in
      "\(entry.fields["model"] ?? "?"), iOS \(entry.fields["ios"] ?? "?"), build \(entry.fields["build"] ?? "?")"
    }
    var seen: Set<String> = []
    let ran = phones.filter { seen.insert($0).inserted }
    var lines = ran.isEmpty ? ["Phone: unknown"] : ran.map { "Phone: \($0)" }
    lines += ["", "| Question | Answer | What was seen |", "| --- | --- | --- |"]
    lines += Judge.verdicts(entries).filter { !$0.question.locks }.map {
      "| \($0.question.title) | \($0.result.rawValue) | \($0.seen.replacingOccurrences(of: "|", with: "/")) |"
    }
    return lines.joined(separator: "\n") + "\n"
  }
}
