import Promises
import Words

/// What iPhone's own alarm page says, beside its Stop button.
public struct AlarmWords: WordBook {
  public let timeToGetUp = Phrase("Time to get up")
  public let imUp = Phrase("I’m up")

  public init(name: AppName) {}

  public var lines: [Line] { [Line(timeToGetUp, .headline), Line(imUp, .button)] }
}
