import Promises
import Words

/// The few words the stage says by itself. Everything else comes with the page.
public struct StageWords: WordBook {
  public let name: AppName
  public init(name: AppName) { self.name = name }
  public init() { self.init(name: .current) }

  public var tapToBringBack: Phrase { Phrase("Tap to bring the screen back") }
  public var moveUp: Phrase { Phrase("Move up") }
  public var moveDown: Phrase { Phrase("Move down") }
  public var apps: Phrase { Phrase("Apps") }
  public var windows: Phrase { Phrase("Windows") }

  /// The apps in a list of them where no phone can say which they are.
  public var madeUpApps: [Phrase] { [Phrase("Messages"), Phrase("Maps")] }

  public var lines: [Line] {
    [Line(tapToBringBack, .text)]
      + [moveUp, moveDown].map { Line($0, .button) }
      + [Line(apps, .label), Line(windows, .label)]
      + madeUpApps.map { Line($0, .label) }
  }
}
