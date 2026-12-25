import CantSleepPages
import Foundation
import Promises
import Start

/// What the night pages ask for: who is called first, the voice, and iPhone's contacts. All of it
/// shares one file, so it's one part.
@MainActor public final class NightKeeper: MadePart {
  /// The names its commands are sent under.
  public static let parts: Set<String> = [HelpCommand.part, VoiceCommand.part]

  public var changed: () -> Void = {} {
    didSet {
      help.changed = changed
      voice?.changed = changed
    }
  }
  private let help: HelpKeeper
  private let voice: VoiceKeeper?
  private let chooseContact: PartContext.ChooseContact?

  public init(_ context: PartContext) {
    let choices = NightChoices(kept: context.kept, disk: context.disk)
    help = HelpKeeper(choices)
    voice = context.speaker.map { VoiceKeeper(choices, speaker: $0) }
    chooseContact = context.chooseContact
  }

  private var both: [any Keeper] { [help] + (voice.map { [$0] } ?? []) }

  public func fill(_ snapshot: inout Snapshot) {
    for keeper in both { keeper.fill(&snapshot) }
  }

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    for keeper in both {
      if let answer = await keeper.carryOut(command, at: now) { return answer }
    }
    return nil
  }

  public func ask(_ question: SystemQuestion) async -> Bool? {
    guard question == .chooseContact, let chooseContact else { return nil }
    let person = await chooseContact()
    help.pick(person)
    return person != nil
  }

  public func forget() {
    for keeper in both { keeper.forget() }
  }
}
