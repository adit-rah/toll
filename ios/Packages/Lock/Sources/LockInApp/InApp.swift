#if os(iOS)
  @preconcurrency import FamilyControls
  import Foundation
  @_exported import LockDevice
  import Promises

  // Only the app loads this. Apple's picker brings all of UIKit, and the monitor has about 6 MB.

  extension LockHere {
    /// The lock for the app. `phone` is this iPhone's own mark.
    public static func app(phone: String?) -> LockHere {
      LockHere(phone: phone) {
        switch AuthorizationCenter.shared.authorizationStatus {
        case .notDetermined: .notAsked
        case .denied: .off
        // The second also lets an app read what's used. This one never asks for it.
        case .approved, .approvedWithDataAccess: .allowed
        @unknown default: .off
        }
      }
    }
  }

  extension AppChoice {
    /// What came out of iPhone's own picker.
    public init(_ chosen: FamilyActivitySelection, keptOpen: FamilyActivitySelection? = nil) {
      let apps = ChosenApps(chosen)
      self.init(
        data: apps.data, count: apps.count, keptOpen: keptOpen.flatMap { ChosenApps($0).data })
    }

    /// To open the picker on what's chosen already.
    public var forPicker: FamilyActivitySelection {
      var chosen = FamilyActivitySelection()
      guard let kept = ChosenApps(data) else { return chosen }
      chosen.applicationTokens = kept.apps
      chosen.webDomainTokens = kept.sites
      chosen.categoryTokens = kept.groups
      return chosen
    }
  }

  extension ChosenApps {
    fileprivate init(_ chosen: FamilyActivitySelection) {
      self.init(
        apps: chosen.applicationTokens, sites: chosen.webDomainTokens,
        groups: chosen.categoryTokens)
    }
  }
#endif
