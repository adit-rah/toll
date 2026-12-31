import Foundation
import Look
import Pages
import Promises

/// The light a page is in. The clock and the lock choose; there's no light or dark setting.
public enum LightLevel: Sendable, Equatable {
  case day, evening, locked, awake, paper

  /// What the page is drawn in. `sky` is what the window says about itself: its hour and its land. A page
  /// for reading takes the hour and leaves the land, so it looks the same in every view.
  public func palette(_ page: Page, _ sky: SkyLook?) -> Palette {
    if self == .paper { return .paper }
    return Palette(hour(page, sky), land: page.layout == .list ? nil : sky?.ground)
  }

  private func hour(_ page: Page, _ sky: SkyLook?) -> Hour {
    if isNight { return .locked }
    if let evening = page.evening { return .evening(evening) }
    return sky?.hour ?? (self == .day ? .day : .evening)
  }

  /// From the lock to the unlock: bigger, lower, still and dim.
  public var isNight: Bool { self == .locked || self == .awake }

  public static func of(_ page: Page, _ now: Snapshot) -> LightLevel {
    // A daytime lock by itself isn't the night, so it keeps the light of its hour.
    let daytimeAlone = now.lock.isOnlyDaytime(usual: now.usual, at: now.now, in: now.calendar)
    switch page.light {
    case .awakeAtNight: return .awake
    case .paper: return .paper
    case .usual: break
    }
    // From the night's lock to its unlock it's night, whatever the page shows.
    if now.lock.isNight, !daytimeAlone { return .locked }
    // A picture of another hour, such as a friend's or one in the shop, is lit by that hour.
    if page.layout != .list, let picture = page.picture {
      switch picture {
      case .friend(let window):
        switch window.hour {
        case .morning, .day: return .day
        case .evening: return .evening
        case .night: return .locked
        }
      case .window(_, at: let time):
        return isDay(hour: time.hour) ? .day : .evening
      case .shared: return .evening
      }
    }
    return isDay(hour: now.calendar.component(.hour, from: now.now)) ? .day : .evening
  }

  /// Whether it's night for whoever holds the phone: then its screen goes dim, and a page left alone goes
  /// black. A friend's night isn't that, nor is a daytime lock.
  public static func isTheirNight(_ page: Page, _ now: Snapshot) -> Bool {
    page.light == .awakeAtNight
      || now.lock.isNight
        && !now.lock.isOnlyDaytime(usual: now.usual, at: now.now, in: now.calendar)
  }

  static func isDay(hour: Int) -> Bool {
    hour >= StageNumbers.darkWordsFromHour && hour < StageNumbers.darkWordsUntilHour
  }
}
