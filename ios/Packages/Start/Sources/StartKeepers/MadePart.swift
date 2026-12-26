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
  /// How the part gets to its file there.
  public let files: any Filing
  /// iPhone's alarms. Nil where nothing should ring, such as in a test.
  public let alarms: (any AlarmPart)?
  /// Asks iPhone to draw the widgets again. iPhone rations this.
  public let redraw: @MainActor () -> Void
  /// The one voice of a running app. Nil where nothing should speak, such as in a test.
  public let speaker: MakeSpeaker?
  /// iPhone's own list of contacts. Nil where there is none.
  public let chooseContact: ChooseContact?

  public typealias MakeSpeaker = @MainActor (VoiceTopic) -> Speaker
  public typealias ChooseContact = @MainActor () async -> SomeoneToCall?

  public init(
    kept: URL?, files: any Filing, alarms: (any AlarmPart)? = nil,
    redraw: @escaping @MainActor () -> Void = {}, speaker: MakeSpeaker? = nil,
    chooseContact: ChooseContact? = nil
  ) {
    self.redraw = redraw
    self.kept = kept
    self.files = files
    self.alarms = alarms
    self.speaker = speaker
    self.chooseContact = chooseContact
  }

  public init(
    kept: URL?, disk: any Disk = PhoneDisk(), alarms: (any AlarmPart)? = nil,
    redraw: @escaping @MainActor () -> Void = {}, speaker: MakeSpeaker? = nil,
    chooseContact: ChooseContact? = nil
  ) {
    self.init(
      kept: kept, files: PlainFiles(disk), alarms: alarms, redraw: redraw, speaker: speaker,
      chooseContact: chooseContact)
  }
}

/// A part the app makes by itself: one file in Parts/, named for the type. Nothing else lists it, and
/// `ios/scripts/write-found.sh` finds it there.
@MainActor public protocol MadePart: HostedPart {
  init(_ context: PartContext)
}
