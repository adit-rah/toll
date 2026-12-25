import CantSleepPages
import HealthPages
import HomePages
import LockSettingsPages
import LockedPages
import Promises
import SetupPages
import StageRules
import TroublePages

/// Every feature the app has. A feature that isn't here can't be opened, and its pages aren't checked.
public enum AllPages {
  /// One line a feature, in order of the alphabet.
  public static let features: [any Feature.Type] = [
    CantSleepFlow.self,
    Health.self,
    Home.self,
    LockSettings.self,
    LockedFlow.self,
    TonightSheets.self,
    Setup.self,
    TroubleFlow.self,
  ]

  public static var list: FeatureList {
    features.reduce(FeatureList()) { list, feature in add(feature, to: list) }
  }

  /// For when the app itself didn't open: the page that says so, and help. Neither needs a part of the
  /// app.
  public static var bare: FeatureList {
    features.filter { !Set($0.pages).isDisjoint(with: [barePage, PageID("help")]) }
      .reduce(FeatureList()) { list, feature in add(feature, to: list) }
  }
  public static let barePage = PageID.didntOpen

  private static func add<F: Feature>(_ feature: F.Type, to list: FeatureList) -> FeatureList {
    list.adding(feature)
  }
}
