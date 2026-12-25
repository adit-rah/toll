import Promises
import Words

/// What iPhone's own alarm page says, beside its Stop button, and what a page says when iPhone won't
/// ring.
public struct AlarmWords: WordBook, Sendable {
  public let timeToGetUp = Phrase("Time to get up")
  public let imUp = Phrase("I’m up")

  public init(name: AppName) {}

  public func setYourOwn(_ time: TimeOfDay) -> Phrase {
    Phrase("Set your own alarm for \(Format.time(time)).")
  }

  public var lines: [Line] {
    [Line(timeToGetUp, .headline), Line(imUp, .button)]
      + [TimeOfDay(7), .init(0), .init(22, 45)].map { Line(setYourOwn($0), .headline) }
  }
}
