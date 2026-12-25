import CantSleepPages
import FreeTimePages
import HealthPages
import HomePages
import InvitePages
import LockSettingsPages
import LockedPages
import PlanPages
import Promises
import QuestionPages
import SetupPages
import StageRules
import SundayPages

/// Every feature the app has. A feature that isn't here can't be opened, and its pages aren't checked.
public enum AllPages {
  /// One line a feature, in order of the alphabet.
  public static let features: [any Feature.Type] = [
    CantSleepFlow.self,
    FreeTimeFlow.self,
    Health.self,
    Home.self,
    Invite.self,
    LockSettings.self,
    LockedFlow.self,
    Questions.self,
    Setup.self,
    Sunday.self,
    TonightSheets.self,
    YourPlan.self,
  ]

  public static var list: FeatureList {
    features.reduce(FeatureList()) { list, feature in add(feature, to: list) }
  }

  private static func add<F: Feature>(_ feature: F.Type, to list: FeatureList) -> FeatureList {
    list.adding(feature)
  }
}
