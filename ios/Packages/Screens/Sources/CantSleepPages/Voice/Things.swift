import Promises

/// What the voice names. Each is an ordinary thing that's easy to picture. A new one has to be calm and
/// say nothing about sleep, the time, illness, work or danger: a test reads them all.
public enum Things {
  public static func of(_ topic: VoiceTopic) -> [String] {
    switch topic {
    case .house: house
    case .food: food
    case .gardens: gardens
    case .trains: trains
    case .seaside: seaside
    case .mix: house + food + gardens + trains + seaside
    }
  }

  static func list(_ words: String) -> [String] {
    words.split(whereSeparator: { $0 == "," || $0 == "\n" })
      .map { $0.trimmingPrefix(while: \.isWhitespace) }.map(String.init)
  }
}

public enum VoiceTopic: String, Codable, Sendable, CaseIterable {
  case house, food, gardens, trains, seaside, mix
}

/// What the pages ask of the voice. The app hands them to whatever speaks.
public enum VoiceCommand: Codable, Sendable, Equatable {
  case play, stop
  /// Chosen by day, for the nights to come.
  case name(VoiceTopic)

  public static let part = "voice"
}

extension OwnKey where Value == VoiceTopic {
  static var voiceTopic: Self { .init("voice.topic") }
}

extension OwnKey where Value == Listening {
  /// Written by whatever speaks, so the page knows whether anything is playing.
  public static var listening: Self { .init("voice.listening") }
}

extension OwnState {
  public var voiceTopic: VoiceTopic {
    get { self[.voiceTopic] ?? .house }
    set { self[.voiceTopic] = newValue }
  }
}
