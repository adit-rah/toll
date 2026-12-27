import Evening
import Foundation
import Promises
import SavedFiles
import Start

#if os(iOS)
  import Dictation
  import EveningDevice
#endif

/// Free time and tomorrow's tasks in the running app, and the microphone for saying them.
@MainActor public final class EveningKeeper: HearingPart, MadePart {
  public var changed: () -> Void = {}
  private let evening: Evening?
  /// What the pages were last shown, which is what a tap was made on.
  private var seen: Snapshot?
  #if os(iOS)
    private let ears = PhoneEars()
  #endif

  public init(_ context: PartContext) {
    #if os(iOS)
      let reminders: any Reminders = PhoneReminders()
    #else
      let reminders: any Reminders = NoReminders()
    #endif
    evening = context.kept.flatMap {
      Evening(.evening, in: $0, reminders: reminders, files: context.files)
    }
  }

  public func fill(_ snapshot: inout Snapshot) {
    #if os(iOS)
      // Asked before, and perhaps changed in Settings since: pages mustn't ask again at night.
      snapshot.allowed[.microphone] = PhoneEars.microphoneAllowed
      snapshot.allowed[.speech] = PhoneEars.speechAllowed
      snapshot.allowed[.reminders] = PhoneReminders.allowed
    #endif
    evening?.fill(&snapshot)
    seen = snapshot
  }

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    guard case .evening(let asked) = command, var snapshot = seen else { return nil }
    snapshot.now = now
    return await evening?.carryOut(asked, snapshot) == true ? .done : nil
  }

  public func ask(_ question: SystemQuestion) async -> Bool? {
    #if os(iOS)
      switch question {
      case .microphone: return await PhoneEars.askForMicrophone()
      case .speech: return await PhoneEars.askForSpeech()
      case .reminders: return await PhoneReminders.ask()
      default: return nil
      }
    #else
      return nil
    #endif
  }

  public func listen() -> Bool {
    #if os(iOS)
      ears.start()
    #else
      false
    #endif
  }

  public func heard() async -> String {
    #if os(iOS)
      await ears.stop()
    #else
      ""
    #endif
  }

  public func forget() async {
    _ = await heard()
    await evening?.removeReminders()
    seen = nil
  }
}

#if !os(iOS)
  /// There are no Reminders to write to away from an iPhone.
  private struct NoReminders: Reminders {
    func add(_ text: String, at date: Date) async -> String? { nil }
    func remove(_ id: String) async {}
  }
#endif
