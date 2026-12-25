import Foundation
import Promises

/// What one feature adds to the stand-in app, in a file of its own in Parts/, named for the type:
/// nothing here or in `StandInApp` names it. ios/scripts/write-found.sh lists them.
protocol TryPart {
  /// The words it takes after `page-<id>`, each behind a `+`. `Scenario.words` holds those asked for.
  static var words: [String] { get }
  /// `begins` is the made-up moment the app opens at.
  init(_ scenario: Scenario, at begins: Date)
  /// Puts what it stands in for on the snapshot, after everything the app itself puts there.
  func show(in snapshot: inout Snapshot)
  /// Every command the pages send, its own or not.
  mutating func keep(_ command: AppCommand, at now: Date)
}

extension TryPart {
  static var words: [String] { [] }
  func show(in snapshot: inout Snapshot) {}
  mutating func keep(_ command: AppCommand, at now: Date) {}
}
