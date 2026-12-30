import HomePages
import Pages
import Promises
import StageRules
import TroublePages

/// Every feature the app has. A feature that isn't here can't be opened, and its pages aren't checked.
public enum AllPages {
  /// From the files in Features/: `ios/scripts/write-found.sh` writes the list.
  public static let features: [any Feature.Type] = found

  public static var list: FeatureList {
    features.reduce(FeatureList()) { list, feature in add(feature, to: list) }
      .sayingLate { TonightWords.lateRefusal($0) ?? TroubleFlow.unsaved($0) }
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
