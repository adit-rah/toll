import SwiftUI
import TollCore
import TollUI

/// Settings' Dawn row (D123): on or off, and on an LCD iPhone, that it isn't there. A tap pushes
/// Settings › Dawn.
struct DawnRow: View {
  let model: AppModel

  var body: some View {
    NavigationLink(value: HomeRoute.dawn) {
      SettingsRow(Copy.Dawn.row, detail: detail, symbol: .dawn) { Chevron() }
    }
    .buttonStyle(.plain)
  }

  private var detail: String {
    guard model.oled else { return Copy.Dawn.rowLCD }
    return model.state.dawn.on ? Copy.Dawn.rowOn : Copy.Dawn.rowOff
  }
}

/// Settings › Dawn: what it does, the switch, Remind me at bed, See it (a 15-second preview), and
/// what leaving Dusk open all night means. On an LCD iPhone, only why it's off.
struct DawnSettingsView: View {
  let model: AppModel

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ScreenTitle(Copy.Dawn.row, kind: .pushed)
        SetupLine(Copy.Dawn.about(minutes: model.config.dawn.minutes))
          .padding(.top, TollSpacing.titleToLine)
        if model.oled {
          Card {
            CardRow(Copy.Dawn.toggle, detail: Copy.Dawn.toggleDetail, size: .list) {
              IconTile(.dawn, accent: false)
            } trailing: {
              Toggle(Copy.Dawn.toggle, isOn: on).labelsHidden().tint(TollColor.accentFill)
            }
            if model.state.dawn.on { reminder }
            NavigationLink(value: HomeRoute.dawnPreview) {
              SettingsRow(
                Copy.Dawn.seeIt,
                detail: Copy.Dawn.seeItDetail(seconds: model.config.dawn.previewSeconds),
                glyph: true, symbol: .preview
              ) { Chevron() }
            }
            .buttonStyle(.plain)
          }
          .padding(.top, 20)
          Footnote(Copy.Dawn.plugInNote).padding(.top, TollSpacing.underCard)
        } else {
          NoteCard(Copy.Dawn.lcd, symbol: .dawn, severity: .info).padding(.top, 20)
        }
      }
      .tollGutter()
      .padding(.bottom, 24)
    }
    .background(TollColor.bg)
    .tollPushed(Copy.Dawn.row)
    // As Settings › Sleep (D117): the night's own settings hide the tabs, and See it, pushed from
    // here, already did, so they don't come and go on the way in and back (#207).
    .toolbar(.hidden, for: .tabBar)
  }

  /// Off in iOS Settings, only iOS Settings can allow it, so the row leaves for it, as the
  /// heads-up's does.
  @ViewBuilder private var reminder: some View {
    if model.notifications == .denied {
      Button(action: openSystemSettings) {
        SettingsRow(Copy.Dawn.remind, detail: Copy.Dawn.remindDenied, symbol: .dawnReminder) {
          Image(symbol: .openSettings).unredacted()
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(TollColor.accent)
            .accessibilityHidden(true)
        }
      }
      .buttonStyle(.plain)
    } else {
      CardRow(Copy.Dawn.remind, detail: bed.map(Copy.Dawn.remindDetail), size: .list) {
        IconTile(.dawnReminder, accent: false)
      } trailing: {
        Toggle(Copy.Dawn.remind, isOn: remind).labelsHidden().tint(TollColor.accentFill)
      }
    }
  }

  /// Bed, the night's stored start: the reminder comes then.
  private var bed: String? {
    model.state.sleepBlock?.schedule.nextStart(after: model.now, calendar: .current)
      .map { Copy.time($0) }
  }

  private var on: Binding<Bool> {
    Binding(
      get: { model.state.dawn.on },
      set: { $0 ? model.turnOnDawn() : model.turnOffDawn() })
  }

  /// On only when it can arrive: switched on here and allowed by iOS.
  private var remind: Binding<Bool> {
    Binding(
      get: { model.state.dawn.reminder && model.notifications == .allowed },
      set: { on in Task { await model.remindDawn(on) } })
  }
}
