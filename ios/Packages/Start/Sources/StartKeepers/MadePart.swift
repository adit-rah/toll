import CantSleepPages
import Foundation
import Promises
import SavedFiles
import Start
import Voice

/// What a part may be made with.
public struct PartContext {
  /// Where this phone's own files go. Nil when it can't be had: what's kept then lasts until the app
  /// closes.
  public let kept: URL?
  public let disk: any Disk
  /// iPhone's alarms. Nil where nothing should ring, such as in a test.
  public let alarms: (any AlarmPart)?
  /// The one voice of a running app. Nil where nothing should speak, such as in a test.
  public let speaker: MakeSpeaker?
  /// iPhone's own list of contacts. Nil where there is none.
  public let chooseContact: ChooseContact?

  public typealias MakeSpeaker = @MainActor (VoiceTopic) -> Speaker
  public typealias ChooseContact = @MainActor () async -> SomeoneToCall?

  public init(
    kept: URL?, disk: any Disk = PhoneDisk(), alarms: (any AlarmPart)? = nil,
    speaker: MakeSpeaker? = nil, chooseContact: ChooseContact? = nil
  ) {
    self.kept = kept
    self.disk = disk
    self.alarms = alarms
    self.speaker = speaker
    self.chooseContact = chooseContact
  }
}

/// A part the app makes by itself: one file in Parts/, named for the type. Nothing else lists it, and
/// `ios/scripts/write-found.sh` finds it there.
@MainActor public protocol MadePart: HostedPart {
  init(_ context: PartContext)
}
