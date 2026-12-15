import TollCore
import WidgetKit

/// The Lock Screen widget (D159) works its timeline out ahead, but some changes can't be known
/// ahead: a new time zone, a daylight-saving night, an edit applied as the night ends. Every
/// interval the monitor is woken for asks iOS to read it again from the state just saved. WidgetKit
/// is a system framework already in the shared cache, so this adds a few hundred bytes of code and
/// no bundled weight; a reload from here counts against the widget's daily allowance, a few a day.
enum TonightWidgetReload {
  static func now() {
    WidgetCenter.shared.reloadTimelines(ofKind: LockScreenTimeline.widgetKind)
  }
}
