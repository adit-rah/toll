import Promises
import Words

struct WindowWords: WordBook {
  let name: AppName
  var shared: SharedWords { SharedWords(name: name) }
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  let windows = Phrase("Windows")
  let changeTheView = Phrase("Change the view behind your evening.")
  let inUse = Phrase("In use")
  let useNow = Phrase("Use it now")
  let inTheMorning = Phrase("You can change yours in the morning.")

  func name(_ id: WindowID) -> Phrase { shared.windowName(id) ?? shared.rooftops }

  func about(_ id: WindowID) -> Phrase? {
    switch id {
    case .rooftops: Phrase("Smoke rises from a chimney, and the lights go out.")
    case .openSea: Phrase("One ship crosses, a long way out.")
    case .plainSky: Phrase("The quietest one. Only the color changes, and nothing moves.")
    default: nil
    }
  }

  var lines: [Line] {
    [
      Line(windows, .headline), Line(useNow, .button), Line(shared.ok, .button),
      Line(inUse, .label),
    ]
      + ([changeTheView, inTheMorning] + WindowID.free.compactMap { about($0) })
      .map { Line($0, .text) }
      + WindowID.free.map { Line(name($0), .headline) }
  }
}
