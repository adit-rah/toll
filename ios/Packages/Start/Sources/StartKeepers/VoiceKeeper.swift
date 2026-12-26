import CantSleepPages
import Promises
import Start
import Voice

/// The one voice of a running app, and what it was last asked to name.
@MainActor public final class VoiceKeeper: Keeper {
  public let part = VoiceCommand.part
  public var changed: () -> Void = {}
  private let speaker: Speaker
  private let choices: NightChoices
  /// The topic the choices have, as far as they could be read.
  private var kept: VoiceTopic

  /// `speaker` is made with what was chosen before.
  public init(_ choices: NightChoices, speaker: (VoiceTopic) -> Speaker) {
    self.choices = choices
    kept = choices.value.topic ?? .house
    self.speaker = speaker(kept)
    self.speaker.changed = { [weak self] in self?.changed() }
  }

  public func carryOut(_ command: OwnCommand) {
    takeUp()
    speaker.carryOut(command)
    // Only when it's chosen: it begins with none that anyone chose while the file is shut.
    guard case .name(let topic) = command.read(as: VoiceCommand.self, for: part) else { return }
    kept = topic
    choices.keep(topic: topic)
  }

  public func write(into own: inout OwnState) {
    takeUp()
    speaker.write(into: &own)
  }

  public func forget() {
    speaker.forget()
    kept = speaker.topic
  }

  /// The file was opened since.
  private func takeUp() {
    guard let topic = choices.value.topic, topic != kept else { return }
    kept = topic
    speaker.take(topic)
  }
}
