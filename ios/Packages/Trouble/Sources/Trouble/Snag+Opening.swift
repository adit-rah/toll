import Foundation
import Promises

extension Snag {
  /// The app didn't get to its first page, `times` openings in a row.
  public static func didntOpen(
    times: Int, last: Date?, app: String, iOS: String, phone: String
  ) -> Snag { one(.didntOpen, times: times, last: last, app: app, iOS: iOS, phone: phone) }

  /// The first page still waits for what it has to read.
  public static func cantRead(at now: Date, app: String, iOS: String, phone: String) -> Snag {
    one(.cantRead, times: 1, last: now, app: app, iOS: iOS, phone: phone)
  }

  private static func one(
    _ what: What, times: Int, last: Date?, app: String, iOS: String, phone: String
  ) -> Snag {
    Snag(
      app: version(app), iOS: version(iOS), phone: kind(phone),
      events: [Event(what, times: times, last: last)])
  }

  static let notKnown = "Not known"

  /// "1.0.39 (42)" or "26.5". Anything that isn't a version stays here.
  static func version(_ said: String) -> String {
    said.count <= 24 && said.wholeMatch(of: /\d+(\.\d+){0,3}( \(\d+(\.\d+){0,2}\))?/) != nil
      ? said : notKnown
  }

  /// "iPhone18,1". A name someone gave their phone never has this shape.
  static func kind(_ said: String) -> String {
    said.wholeMatch(of: /(iPhone|iPad|iPod)\d{1,3},\d{1,2}/) != nil ? said : notKnown
  }
}
