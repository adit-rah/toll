#if os(iOS)
  import AVFoundation
  import Foundation
  import CantSleepPages
  import Voice

  public enum PhoneVoice {
    /// The one speaker of a running app.
    @MainActor public static func speaker(
      topic: VoiceTopic, alarm: @escaping (Date) -> Date?
    ) -> Speaker {
      let mouth = PhoneMouth()
      let speaker = Speaker(
        mouth, topic: topic, calendar: { Calendar.current }, now: { Date() },
        sleep: { try? await Task.sleep(for: .seconds($0)) }, alarm: alarm,
        random: { UInt64.random(in: .min ... .max) })
      mouth.cut = { [weak speaker] in speaker?.hush() }
      mouth.taken = { [weak speaker] in speaker?.interrupted() }
      mouth.free = { [weak speaker] in speaker?.resumed(mayGoOn: $0) }
      return speaker
    }
  }
#endif
