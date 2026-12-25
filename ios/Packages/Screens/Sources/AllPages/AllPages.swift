import DayPages
import HomePages
import InvitePages
import LockSettingsPages
import PlanPages
import Promises
import QuestionPages
import StageRules
import SundayPages
import TrialPages

/// Every feature the app has. A feature that isn't here can't be opened, and its pages aren't checked.
public enum AllPages {
  /// One line a feature, in order of the alphabet.
  public static let features: [any Feature.Type] = [
    YourDay.self,
    Home.self,
    TonightSheets.self,
    Invite.self,
    LockSettings.self,
    YourPlan.self,
    Questions.self,
    Sunday.self,
    TenDays.self,
  ]

  public static var list: FeatureList {
    features.reduce(FeatureList()) { list, feature in add(feature, to: list) }
  }

  private static func add<F: Feature>(_ feature: F.Type, to list: FeatureList) -> FeatureList {
    list.adding(feature)
  }
}
