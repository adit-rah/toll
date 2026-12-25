import CantSleepPages
import Promises
import Start
import Voice

/// The one voice of a running app, and what it was last asked to name.
@MainActor public final class VoiceKeeper: Keeper {
  public let part = VoiceCommand.part
  public var changed: () -> Void = {}
  private let speaker: Speaker

  /// `speaker` is made with what was chosen before.
  public init(_ choices: NightChoices, speaker: (VoiceTopic) -> Speaker) {
    self.speaker = speaker(choices.value.topic ?? .house)
    self.speaker.changed = { [weak self, weak choices] in
      guard let self else { return }
      choices?.change { $0.topic = self.speaker.topic }
      self.changed()
    }
  }

  public func carryOut(_ command: OwnCommand) { speaker.carryOut(command) }

  public func write(into own: inout OwnState) { speaker.write(into: &own) }

  public func forget() { speaker.hush() }
}
