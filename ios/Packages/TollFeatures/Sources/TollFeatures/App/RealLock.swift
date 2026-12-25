import EarlierFiles
import Foundation
import LockInApp
import Promises
import SavedFiles
import Start
import StartDevice

// The app's root is the one place that may load both the lock and the start, so they're joined here.

// Both are this app's own, and neither package may load the other.
// swift-format-ignore: AvoidRetroactiveConformances
extension LockHere: @retroactive StartingLock {
  public func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    await begin(with: LockStart(start, nights: nights), at: now)
  }
}

extension AppLock {
  static let here = AppLock(
    make: { LockHere.app(phone: $0) }, openAll: { LockHere.openAll() })
}

extension LockStart {
  fileprivate init(_ start: Beginning, nights: [NightRecord]) {
    switch start {
    case .earlier(let old):
      self.init(
        usual: old.chosen.usual, rules: old.chosen.rules, apps: AppChoice(old.chosen.apps),
        daytime: old.chosen.daytime,
        daytimeApps: old.chosen.daytimeApps.mapValues(AppChoice.init), counted: old.counted,
        nights: nights, isPaused: old.paused != nil, pausedUntil: old.paused?.until)
    case .backup(let copy):
      // A backup has no apps: they're chosen again on a new iPhone.
      self.init(
        usual: copy.usual, rules: copy.rules, apps: AppChoice(), daytime: copy.daytime,
        nights: nights)
    case .nothing:
      self.init(usual: nil, apps: AppChoice(), nights: nights)
    }
  }
}

extension AppChoice {
  /// The earlier app's choice is iPhone's own data, so only iPhone can count it.
  fileprivate init(_ apps: HandOver.Apps) {
    self.init(
      data: apps.data, count: apps.count ?? ChosenApps(apps.data)?.count ?? 0,
      keptOpen: apps.keptOpen)
  }
}
