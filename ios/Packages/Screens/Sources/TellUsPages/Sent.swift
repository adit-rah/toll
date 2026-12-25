import Foundation
import Promises
import Words

/// What a letter to us says about the app itself, and where it goes. The app puts it in the snapshot.
public struct ThisApp: Codable, Sendable, Equatable {
  /// "1.0.39 (42)".
  public var app: String
  /// "26.5".
  public var iOS: String
  /// Nil when this build has none. iPhone's share sheet is used then.
  public var address: String?

  public init(app: String, iOS: String, address: String?) {
    self.app = app
    self.iOS = iOS
    self.address = address
  }
}

extension OwnKey where Value == ThisApp {
  public static var thisApp: Self { .init("this-app") }
}

/// One line of what we'd get. The page and the letter are made of the same ones, and nothing but what
/// someone answered or wrote and the two versions has a way in: no lock time, no sleep, no name.
struct SentLine: Equatable {
  let name: Phrase
  let says: Phrase
  var text: String { "\(name.text): \(says.text)" }

  static func all(_ state: TellUs.State, _ about: ThisApp?) -> [SentLine] {
    let words = TellUsWords()
    var lines: [SentLine] = []
    func add(_ name: Phrase, _ says: String) {
      let says = says.trimmingCharacters(in: .whitespacesAndNewlines)
      if !says.isEmpty { lines.append(SentLine(name: name, says: Phrase(says))) }
    }
    add(words.whatYouWrote, state.wrote)
    if let locking = state.locking { add(words.stillLocking, words.says(locking).text) }
    add(words.oneChange, state.change)
    if let talk = state.mayTalk { add(words.mayWeTalk, words.says(talk).text) }
    // The versions alone are no letter.
    guard !lines.isEmpty, let about else { return lines }
    add(words.appVersion, about.app)
    add(words.iOSVersion, about.iOS)
    return lines
  }

  /// An email they can still change, for iPhone to open. Nil with nobody to send it to.
  static func email(_ lines: [SentLine], to address: String?) -> URL? {
    guard let address, address.contains("@") else { return nil }
    var link = URLComponents()
    link.scheme = "mailto"
    link.path = address
    link.queryItems = [
      URLQueryItem(name: "subject", value: TellUsWords().aboutTheApp.text),
      URLQueryItem(name: "body", value: lines.map(\.text).joined(separator: "\n\n")),
    ]
    return link.url
  }
}
