import Foundation
import Look
import Promises
import Words

/// Every file of the page. A browser never sends what follows a link's `#`, and the page runs nothing
/// that could read it.
public struct Site: Sendable {
  /// The windows a link can name. A test keeps these the same as the ones that can be drawn.
  public static let windows = [
    "roofs", "sea", "plain", "lake", "rain", "train", "snow", "wing", "orbit",
  ]
  /// Nothing loads but the page's own style, letters and pictures.
  public static let policy =
    "default-src 'none'; style-src 'self'; font-src 'self'; img-src 'self'; "
    + "base-uri 'none'; form-action 'none'"

  /// Where the app is got.
  let store: URL
  /// The app as Apple names it to open its links: team, a full stop, bundle id.
  let app: String
  let name: AppName

  public init(store: URL, app: String, name: AppName = .current) {
    self.store = store
    self.app = app
    self.name = name
  }

  /// Text files by path. The font and its licence are copied beside them.
  public func files() -> [String: String] {
    var files: [String: String] = [:]
    for window in Self.windows {
      let page = page(WindowID(rawValue: window))
      for shape in WindowLook.Shape.allCases {
        for frame in WindowLook.Frame.allCases {
          files["\(window)/\(shape.rawValue)/\(frame.rawValue).html"] = page
        }
      }
    }
    // A window this copy of the page has never heard of still gets a page.
    files["404.html"] = page(.plainSky)
    files["style.css"] = Style.sheet
    files[".well-known/apple-app-site-association"] = """
      {"applinks":{"details":[{"appIDs":["\(app)"],"components":[{"/":"/*/*/*"}]}]}}

      """
    files["_headers"] = """
      /*
        Content-Security-Policy: \(Self.policy); frame-ancestors 'none'
        Referrer-Policy: no-referrer
        X-Content-Type-Options: nosniff
        X-Robots-Tag: noindex
      /.well-known/apple-app-site-association
        Content-Type: application/json

      """
    return files
  }

  func page(_ window: WindowID) -> String {
    let words = InvitePageWords(name: name)
    func text(_ phrase: Phrase) -> String { Self.escaped(phrase.text) }
    return """
      <!doctype html>
      <html lang="en">
      <head>
      <meta charset="utf-8">
      <meta http-equiv="Content-Security-Policy" content="\(Self.policy)">
      <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
      <meta name="referrer" content="no-referrer">
      <meta name="robots" content="noindex">
      <meta property="og:title" content="\(text(words.cardTitle))">
      <meta property="og:description" content="\(text(words.cardDetail))">
      <title>\(text(words.cardTitle))</title>
      <link rel="stylesheet" href="/style.css">
      </head>
      <body>
      <div class="view" aria-hidden="true">\(View.svg(window))</div>
      <main>
      <p class="name">\(Self.escaped(name.text))</p>
      <h1>\(text(words.title))</h1>
      <p>\(text(words.lead))</p>
      <div class="room"></div>
      <div class="foot">
      <p class="about">\(text(words.about))</p>
      <a class="get" href="\(Self.escaped(store.absoluteString))">\(text(words.get))</a>
      <details><summary>\(text(words.haveIt))</summary><p>\(text(words.tapAgain))</p></details>
      </div>
      </main>
      </body>
      </html>

      """
  }

  static func escaped(_ text: String) -> String {
    text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
  }
}
