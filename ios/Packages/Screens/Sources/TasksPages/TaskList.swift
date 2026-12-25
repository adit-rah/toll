/// Makes a list of what was typed or said, by its punctuation and nothing else. No word in it is
/// looked at but a leading "and" or "then".
enum TaskList {
  static func items(in text: String) -> [String] {
    var items: [String] = []
    var current = ""
    let characters = Array(text)
    for (index, character) in characters.enumerated() {
      let endsOne =
        character.isNewline
        || ".!?;,".contains(character)
          && (index + 1 == characters.count || characters[index + 1].isWhitespace)
      if endsOne {
        items.append(current)
        current = ""
      } else {
        current.append(character)
      }
    }
    items.append(current)
    return items.compactMap(tidied)
  }

  private static func tidied(_ item: String) -> String? {
    var words = item.split(whereSeparator: \.isWhitespace)
    while let first = words.first?.lowercased(), first == "and" || first == "then" {
      words.removeFirst()
    }
    let joined = words.joined(separator: " ")
    guard let first = joined.first else { return nil }
    return first.uppercased() + joined.dropFirst()
  }
}
