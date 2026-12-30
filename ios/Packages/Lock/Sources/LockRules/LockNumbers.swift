import Foundation

/// Every number the lock goes by.
public enum LockNumbers {
  /// The version of the lock's rules. Raise it with every change to when apps lock or unlock: each
  /// night keeps the number it ran under, so a change can be compared with the nights before it.
  public static let version = 6

  /// How long "Undo" works after locking by hand, and longer from a widget, which is redrawn late.
  static let undo: TimeInterval = 10
  static let undoFromWidget: TimeInterval = 300

  /// "I need 5 minutes": the wait, then how long apps stay unlocked. "It's urgent" has no wait.
  static let wait: TimeInterval = 60
  package static let unlocked: TimeInterval = 300
  /// When iPhone refuses the timer of the last way out: how often it opens apps once more, and how many
  /// seconds apart.
  package static let looksAfterRefusal = 6
  package static let betweenThose: TimeInterval = 0.5
  static let help: TimeInterval = 3600
  /// Locked again this soon, an unlock isn't counted.
  static let givenBack: TimeInterval = 120
  /// How long after the button on a locked app an unlock was still asked for from there.
  static let askedLasts: TimeInterval = 300
  /// How long after a tap in a locked app's menu the app still opens on what was tapped.
  package static let lineLasts: TimeInterval = 180

  /// How long "It's urgent" waits at most for the disk to say it was used. It then opens apps all the same.
  package static let markLasts: TimeInterval = 0.1
  /// How long a way out in a locked app's menu waits for the lock, before it opens apps without it.
  package static let outPatience: TimeInterval = 1
  /// How long it waits for iPhone to take the timer that locks them again. It then opens apps all the same.
  package static let timerLasts: TimeInterval = 0.5
  /// How long after that it may open them once more, where the disk can't say that they're still let out.
  package static let wishLasts: TimeInterval = 10
  /// How many ways out its file holds that no look has seen.
  package static let marks = 3
  /// How long after it the lock is looked at in any case.
  static let soonAfter: TimeInterval = 60

  /// By how much iPhone itself puts its clock right.
  package static let putRight: TimeInterval = 10

  /// How long a look takes at most. After that it was probably stopped, or iPhone doesn't answer it.
  package static let lookLasts: TimeInterval = 60
  /// For how long the others mind the mark of a look that never ended: as long as any lock can last. The
  /// program may only be asleep, and shut apps with its next call when it wakes.
  package static let lookingLasts = longest
  /// How long after another look began the lock is looked at every few minutes. After that the other is either
  /// gone or asleep for long, and three times an hour will do. Not less: what it shuts when it wakes can be after the
  /// unlock time, and stays shut until the next look.
  package static let mindedOften: TimeInterval = 1200
  /// How long a tap waits for the one before it.
  package static let inLine: TimeInterval = 1
  /// How often a look starts again when others came in between.
  package static let looks = 6
  /// A command that gets its turn this soon after the tap is never late.
  static let soon: TimeInterval = 60
  /// How long someone who asked for apps to be locked still expects it.
  static let remembered: TimeInterval = 600

  /// How far before the usual lock time someone can lock. How far after it is `LockCommand.latest`.
  static let earliest: TimeInterval = 6 * 3600
  /// Usual times moved by this much since a choice was made are still for the same sleep.
  static let movedSince: TimeInterval = 2 * 3600
  /// No lock is longer than this, whoever asks for it.
  static let longest: TimeInterval = 14 * 3600
  /// Nothing locks for less than this, and iPhone takes no timer shorter than it.
  static let shortest: TimeInterval = 15 * 60
  /// Before the unlock time, when "I'm up" unlocks until tonight.
  static let morning: TimeInterval = 3600

  /// A lock or an unlock this soon after its time was on time.
  static let onTime: TimeInterval = 120
  /// How long the last known place still says where someone is.
  static let placeLasts: TimeInterval = 24 * 3600

  /// How far the lock looks for the next one, and how many moments it goes through at most.
  static let ahead: TimeInterval = 8 * 86_400
  static let momentsAhead = 60

  static let nightPatterns = 3
  static let daytimePatterns = 3
  /// What iPhone allows the app and its extensions together.
  public static let timers = 20

  /// One for each list of apps that's locked at the same time. iPhone allows a program 50.
  /// "Delete everything" opens this many by name, and can't find more.
  public static let shields = 20

  /// A second look this long after a lock time, in case the first never came.
  static let secondLook = 10
  /// The check after an unlock time: how long it runs, and its own second look.
  static let checkMinutes = 300
  static let endCheck: TimeInterval = 7200
  static let retry: TimeInterval = 300
  static let middayFrom = 12 * 60 + 1
  static let middayMinutes = 359

  /// A timer's call this long before its moment is for that moment.
  static let justBefore: TimeInterval = 2
  /// A clock this far from the time the lock counted by itself was set by someone.
  static let clockMoved: TimeInterval = 60
  /// Put back by no more than this, the clock took a step, as iPhone's own does now and then.
  static let clockStep: TimeInterval = 3600
  /// Set forward and back by hand, it's right again to within this.
  static let nearlyRight: TimeInterval = 300
  static let pastKept = 20
  static let faultsKept = 60
  static let nightsKept = 40
  /// How many files that couldn't be read are kept, and how long.
  package static let asides = 3
  static let asideLasts: TimeInterval = 60 * 86_400
}
