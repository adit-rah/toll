import CantSleepPages
import HealthPages
import HomePages
import InvitePages
import LearnPages
import LockSettingsPages
import LockedPages
import PlanPages
import Promises
import QuestionPages
import SettingsPages
import SetupPages
import StageRules
import SundayPages

/// Every feature the app has. A feature that isn't here can't be opened, and its pages aren't checked.
public enum AllPages {
  /// One line a feature, in order of the alphabet.
  public static let features: [any Feature.Type] = [
    CantSleepFlow.self,
    Health.self,
    Home.self,
    Invite.self,
    Learn.self,
    Studies.self,
    LockSettings.self,
    LockedFlow.self,
    Questions.self,
    About.self,
    Changes.self,
    DeleteAll.self,
    Settings.self,
    Switches.self,
    WorkedOut.self,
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
