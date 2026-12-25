import Foundation

/// A message's sentence as the widget sets it: what it's about, small, and the time under it, large.
enum TitleLines {
  /// What may stand large at the end of a sentence.
  private static let endings = [
    "[0-9]{1,2}:[0-9]{2} [ap]m", "midnight", "noon", "[0-9]{1,2} h [0-9]{1,2} min",
    "Sunday|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday",
  ].joined(separator: "|")

  static func split(_ title: String) -> (lead: String, big: String?) {
    var said = title
    if said.hasSuffix(".") { said.removeLast() }
    guard let range = said.range(of: "(?<= )(\(endings))$", options: .regularExpression),
      range.lowerBound > said.startIndex
    else { return (title, nil) }
    return (String(said[..<range.lowerBound].dropLast()), String(said[range]))
  }
}
