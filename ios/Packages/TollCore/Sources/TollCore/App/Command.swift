import Foundation

/// Every change to the shared state, from a screen, an extension or a region event
/// (docs/architecture.md). `Engine.apply` performs it; reconcile then decides what must be true.
public enum Command: Sendable {
  /// Setup's answers: the Sleep block, Home if location is in use, and the trial's start (P-2, P-4).
  /// `fit` carries the buffers and Health's answer (#144); without it, a new install has D76's gap
  /// and no buffer after.
  case finishSetup(sleep: Block, home: Place?, trialStart: Date, fit: Fit? = nil)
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
  /// A Tonight card the user put away (#102); it doesn't come back.
  case dismissCard(TonightCard)
  /// Last night's card put away for this morning, by the night's key; the strip still opens it.
  case putAwayLastNight(Date)
  /// The person's heads-up answer, from Tonight's offer or Settings' switch (D68, D132).
  case headsUp(Bool)
  /// iOS's answer, read by the app: settles a heads-up a build with it on by default left (D132).
  case settleHeadsUp(NotificationPermission)
  /// Dawn (D123): on or off, its reminder, and the night's run starting or stopping.
  case dawn(DawnChange)
  /// Settings › Before bed, or the card that offers the gap (D76); held while the night is on (B-3).
  case gap(Gap.Setting)
  /// Monday's card: keep last week's gap.
  case keepGap
  /// Settings: one side's buffer, growing or fixed, and the target it grows toward (#144). The
  /// minutes are held while the night is on (B-3).
  case buffer(Gap.Side, Gap.Setting, target: Int?)
  /// The one-time flow or Settings: sleep and both buffers at once (#144).
  case fit(Fit)
  /// "See how you slept" (#86): the person chose Health after setup; its sleep corrects the night
  /// records from now on. Nothing about the night changes.
  case health(Bool)
  /// Settings › Before bed's helpers: on or off, and the breath's length (D80). Applies at once:
  /// nothing about the night's hours changes.
  case helpers(Helpers)
  /// Personal timing on or off (D65). Off, the lock goes back to the plan from the next night.
  case timing(Bool)
  /// The sleep model's start for the week (`TimingRules.ask`), and its generator after the draw.
  /// Ignored if the question has changed since.
  case hold(Timing.Hold, generator: UInt64)
  case presence(PlaceID, Presence)
  case location(LocationMode)
  /// The places were added afresh to iOS's monitor after Always was given (D153).
  case placesRenewed
  case trialStart(Date)
  /// Legacy Edition bought or not, as the App Store last answered (P-4).
  case purchased(Bool)
  /// What StoreKit said about Legacy Edition and Monthly (D163): read at launch, foreground,
  /// after buying, restoring or managing, and on its transaction updates.
  case store(StoreReading)
  /// Screen Time access as the app read it (#60).
  case screenTime(Bool)
  /// "Pause": the wait starts (D67), for this block, or with nil the one it was asked for (D136).
  case startDoor(BlockID? = nil)
  case cancelDoor
  case lockDoor
  /// When the pause was asked for, from the block screen or Tonight, and for which block (D136);
  /// nil clears both.
  case askDoor(Date?, block: BlockID? = nil)
  /// How a one-time flow went (`Flows`); its defaults apply when it's put off for good.
  case flow(id: String, version: Int, FlowRecord.Outcome)
  /// Settings' "Turn Dusk off" (D141): only while nothing is locked, for one of its lengths.
  case turnOff(DuskOff.Length)
  /// "Turn on", on Tonight or in Settings: at once, whatever the time (D141).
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
  /// This build only reads the state file: a newer one wrote it (`DuskState.minReader`).
  case readOnly
  /// Dusk can't be turned off while something is locked, a pause included, nor before setup or
  /// after the free nights, when it's off already (D141).
  case cannotTurnOff
}
