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
  public var chosen: Phrase { Phrase("Chosen") }
  public var work: Phrase { Phrase("Work") }
  public var freeTime: Phrase { Phrase("Free time") }
  public var everythingElse: Phrase { Phrase("Everything else") }
  public var apps: Phrase { Phrase("Apps") }
  public var locked: Phrase { Phrase("Locked") }

  public var lines: [Line] {
    [Line(tapToBringBack, .text)]
      + [moveUp, moveDown].map { Line($0, .button) }
      + [chosen, work, freeTime, everythingElse, apps, locked].map { Line($0, .label) }
  }
}
