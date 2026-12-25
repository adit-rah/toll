import Foundation

/// Every change to the shared state, from a screen, an extension or a region event
/// (docs/architecture.md). `Engine.apply` performs it; reconcile then decides what must be true.
public enum Command: Sendable {
  /// The lock's own (`LockAction`); each is also named below as it always was (`.saveBlock`).
  case lock(LockAction)
  /// Setup's answers: the Sleep block, Home if location is in use, and the trial's start (P-2, P-4).
  /// `fit` carries the buffers and Health's answer (#144); without it, a new install has D76's gap
  /// and no buffer after.
  case finishSetup(sleep: Block, home: Place?, trialStart: Date, fit: Fit? = nil)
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
  case trialStart(Date)
  /// What StoreKit said about Lifetime and Monthly (D163): read at launch, foreground,
  /// after buying, restoring or managing, and on its transaction updates.
  case store(StoreReading)
  /// How a one-time flow went (`Flows`); its defaults apply when it's put off for good.
  case flow(id: String, version: Int, FlowRecord.Outcome)
}

extension Command {
  public static func saveBlock(_ block: Block) -> Command { .lock(.saveBlock(block)) }
  public static func deleteBlock(_ id: BlockID) -> Command { .lock(.deleteBlock(id)) }
  public static func savePlace(_ place: Place) -> Command { .lock(.savePlace(place)) }
  public static func setHome(_ place: Place) -> Command { .lock(.setHome(place)) }
  public static var useAnywhere: Command { .lock(.useAnywhere) }
  public static func presence(_ place: PlaceID, _ presence: Presence) -> Command {
    .lock(.presence(place, presence))
  }
  public static func location(_ mode: LocationMode) -> Command { .lock(.location(mode)) }
  public static var placesRenewed: Command { .lock(.placesRenewed) }
  public static func screenTime(_ allowed: Bool) -> Command { .lock(.screenTime(allowed)) }
  public static func startDoor(_ block: BlockID? = nil) -> Command { .lock(.startDoor(block)) }
  public static var cancelDoor: Command { .lock(.cancelDoor) }
  public static var lockDoor: Command { .lock(.lockDoor) }
  public static func askDoor(_ at: Date?, block: BlockID? = nil) -> Command {
    .lock(.askDoor(at, block: block))
  }
  public static func turnOff(_ length: DuskOff.Length) -> Command { .lock(.turnOff(length)) }
  public static var turnOn: Command { .lock(.turnOn) }
}
