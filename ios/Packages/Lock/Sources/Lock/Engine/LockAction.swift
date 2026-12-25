import Foundation

/// Everything that can change the lock, from a screen, an extension or a region event
/// (docs/architecture.md). `Engine.act` performs it; reconcile then decides what must be true.
public enum LockAction: Sendable {
  /// Setup's answers: the Sleep block, and Home if location is in use.
  case finishSetup(sleep: Block, home: Place?)
  /// Add a block, or change one; held while it is active (B-3). Its switch follows `BlockSwitch`:
  /// never off inside its hours, and on inside them from the next start (#161).
  case saveBlock(Block)
  /// Remove a block; held while it is active. The Sleep block cannot be removed.
  case deleteBlock(BlockID)
  /// Add a place or move one; held while an active block uses it.
  case savePlace(Place)
  /// "Only when I'm home" (D68): save Home and have the Sleep block wait for it; held while it's on.
  case setHome(Place)
  /// "Use anywhere": the Sleep block stops waiting for home; held while it's on (B-3). Home stays
  /// saved, so setting it again opens where it was.
  case useAnywhere
  case presence(PlaceID, Presence)
  case location(LocationMode)
  /// The places were added afresh to iOS's monitor after Always was given (D153).
  case placesRenewed
  /// Screen Time access as the app read it (#60).
  case screenTime(Bool)
  /// "Pause": the wait starts (D67), for this block, or with nil the one it was asked for (D136).
  case startDoor(BlockID? = nil)
  case cancelDoor
  case lockDoor
  /// When the pause was asked for, and for which block (D136); nil clears both.
  case askDoor(Date?, block: BlockID? = nil)
  /// Off (D141): only while nothing is locked, for one of its lengths.
  case turnOff(DuskOff.Length)
  /// On again: at once, whatever the time (D141).
  case turnOn
}

public enum CommandError: Error, Equatable, Sendable {
  case door(DoorRules.Refusal)
  case noSleepBlock
  case sleepBlockCannotBeDeleted
  /// The night has no switch, and another block can't be turned off inside its hours (#161).
  case cannotSwitchOff
  case tooManyBlocks
  case tooManyWindows
  case tooManyApps
  /// More apps kept open inside a block's categories than `blocks.maxKeptOpen` (D140).
  case tooManyKeptOpen
  case tooManyPlaces
  case invalidSchedule
  /// Empty, or longer than the block screen's title holds (#62).
  case invalidName
  case unknownPlace
  /// This build only reads the state file: a newer one wrote it.
  case readOnly
  /// It can't be turned off while something is locked, a pause included, nor when nothing may lock
  /// anyway (D141).
  case cannotTurnOff
}
