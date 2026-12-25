import Foundation
import Promises

/// What can be found wrong with a sentence by looking at it alone. Whether it's useful where it shows
/// still takes someone reading each screen.
public enum WordCheck {
  public enum Fault: Sendable, Hashable {
    case empty
    case timeAsWord, timeWithoutAmPm, bareNumber, twelveOClock, rangeWithDash, lengthWithoutMin
    case countAsWord, dayAsOrdinal, testDayAlone
    /// A word that isn't used, with what to say instead.
    case word(say: String)
    case nounIs, punctuation, twoPartHeadline, appSaysI
    case tooLong(limit: Int, length: Int)
    /// A widget can be drawn late, so it can't count down.
    case staleIfLate
    case aboutFriend
    /// The real name, when another one was given.
    case oldName
  }

  public struct Finding: Sendable, Hashable {
    public let text: String
    public let place: Place
    public let fault: Fault
  }

  public static func faults(in text: String, at place: Place, name: AppName = .current) -> [Fault] {
    let plain = plain(text)
    if plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return [.empty] }
    var found = (Rules.all + Rules.about(Self.plain(name.text)))
      .filter { $0.applies(place) && $0.matches(plain) }.map(\.fault)
    if let limit = Rules.limit(place), plain.count > limit {
      found.append(.tooLong(limit: limit, length: plain.count))
    }
    return found
  }

  /// Both what's drawn and what VoiceOver says. A spoken form may be longer.
  public static func findings(in lines: [Line], name: AppName = .current) -> [Finding] {
    lines.flatMap { line -> [Finding] in
      var faults = faults(in: line.phrase.text, at: line.place, name: name)
      if let spoken = line.phrase.spoken {
        faults += Self.faults(in: spoken, at: .label, name: name)
      }
      let old = plain(AppName.current.text)
      if name != .current,
        plain(line.phrase.text).contains(old) || plain(line.phrase.voice).contains(old)
      {
        faults.append(.oldName)
      }
      return faults.map { Finding(text: line.phrase.text, place: line.place, fault: $0) }
    }
  }

  /// Glued spaces read as spaces, and a straight apostrophe as a curly one.
  private static func plain(_ text: String) -> String {
    text.replacingOccurrences(of: "\u{a0}", with: " ")
      .replacingOccurrences(of: "\u{2011}", with: "-")
      .replacingOccurrences(of: "'", with: "’")
  }

  /// A whole book, under the real name and again under a longer made-up one.
  public static func findings<Book: WordBook>(in book: Book.Type) -> [Finding] {
    [AppName.current, .placeholder].flatMap {
      findings(in: Book(name: $0).lines, name: $0)
    }
  }
}
