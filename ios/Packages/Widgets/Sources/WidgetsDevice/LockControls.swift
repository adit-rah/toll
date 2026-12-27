#if canImport(WidgetKit) && os(iOS)
  import AppIntents
  import SwiftUI
  import WidgetKit
  import WidgetRules
  import Words

  public struct LockNowControl: ControlWidget {
    public init() {}

    public var body: some ControlWidgetConfiguration {
      StaticControlConfiguration(kind: "lock-now") {
        ControlWidgetButton(action: ControlLockIntent()) {
          Label(SharedWords().lockNow.text, systemImage: "lock.fill")
        }
      }
      .displayName("Lock now")
    }
  }

  public struct CantSleepControl: ControlWidget {
    public init() {}

    public var body: some ControlWidgetConfiguration {
      StaticControlConfiguration(kind: "cant-sleep") {
        ControlWidgetButton(action: CantSleepIntent()) {
          Label(WidgetWords(name: .current).cantSleep.text, systemImage: "moon.fill")
        }
      }
      .displayName("Can’t sleep")
    }
  }
#endif
