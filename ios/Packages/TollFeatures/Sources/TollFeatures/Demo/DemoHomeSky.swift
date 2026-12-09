#if DEBUG
  import Foundation
  import TollCore

  /// Tonight's sky (D144): `home-sky-<nights>-<light>`, the nights lit and the hour's light, with
  /// the default tunables (variant B); `home-sky-a-<nights>-<light>` with variant A's. The night's
  /// light is rendered locked, as Tonight is at 11:40 pm; from 7 nights on the free nights are
  /// over and bought.
  extension DemoScenario {
    /// The tunables a demo runs with: variant A's sky for `home-sky-a-…`, the defaults otherwise.
    var skyConfig: TollConfig {
      var config = TollConfig.defaults
      if rawValue.hasPrefix("home-sky-a-") { config.sky = .tonightQuiet }
      return config
    }

    var homeSky: (nights: Int, light: TonightSky.Light)? {
      let parts = rawValue.split(separator: "-").filter { $0 != "a" }
      guard parts.count == 4, parts[0] == "home", parts[1] == "sky",
        let nights = Int(parts[2]), let light = TonightSky.Light(rawValue: String(parts[3]))
      else { return nil }
      return (nights: nights, light: light)
    }

    /// The clock each light is rendered at: 1 pm, 7:55 pm, 11:40 pm, 5:40 am.
    var homeSkyTime: (hour: Int, minute: Int)? {
      switch homeSky?.light {
      case .day: (hour: 13, minute: 0)
      case .evening: (hour: 19, minute: 55)
      case .night: (hour: 23, minute: 40)
      case .morning: (hour: 5, minute: 40)
      case nil: nil
      }
    }
  }
#endif
