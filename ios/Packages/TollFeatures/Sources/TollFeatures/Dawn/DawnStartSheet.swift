import SwiftUI
import TollCore
import TollUI

/// Dawn's start sheet (D123): said plainly before it starts. When the rise comes and full light;
/// whether the phone is charging, or its battery when it isn't; to leave it facing the person, and
/// that it won't lock by itself; that Dawn makes no sound; and, if they use Sleep Focus, that it
/// keeps other apps' notifications off (D134). Under `startBattery` unplugged, Start waits for the
/// cable, read again every few seconds while the sheet is up.
struct DawnStartSheet: View {
  let model: AppModel
  let night: DawnNight
  let start: () -> Void
  let cancel: () -> Void
  /// Demos pin the clock.
  var now: () -> Date = { Date() }
  @State private var power: DawnPower?

  /// Four facts since D134: tall enough that the last isn't under Start.
  static let height: CGFloat = 590
  private static let recheck: Duration = .seconds(2)

  var body: some View {
    let sheet = DawnSheet(
      night: night, power: power ?? model.dawnPower(), now: now(), calendar: .current,
      config: model.config)
    SheetPage(height: Self.height, overhang: 16) {
      IconTile(.dawn, size: .sheet, accent: false)
      SheetTitle(sheet.title).padding(.top, 18)
      SheetBody(sheet.detail)
      VStack(alignment: .leading, spacing: 14) {
        fact(symbol(sheet.power), sheet.powerLine, strong: true)
        fact(.awake, Copy.Dawn.staysOpen)
        fact(.wake, Copy.Dawn.noSound)
        fact(.focus, Copy.Dawn.focus)
      }
      .padding(.top, 22)
    } actions: {
      PrimaryButton(Copy.Dawn.go, action: start).disabled(!sheet.canStart)
      QuietButton(Copy.Dawn.notNow, action: cancel)
        .frame(maxWidth: .infinity)
        .frame(minHeight: TollSpacing.minTapTarget)
    }
    .task {
      while !Task.isCancelled {
        power = model.dawnPower()
        try? await Task.sleep(for: Self.recheck)
      }
    }
  }

  private func symbol(_ power: DawnSheet.Power) -> TollSymbol {
    switch power {
    case .charging: .charging
    case .unplugged: .unplugged
    case .low: .lowBattery
    }
  }

  private func fact(_ symbol: TollSymbol, _ text: String, strong: Bool = false) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Image(symbol: symbol).unredacted()
        .tollGlyph(15, weight: .medium)
        .foregroundStyle(TollColor.label2)
        .frame(minWidth: 24)
        .accessibilityHidden(true)
      Text(text)
        .tollType(strong ? .rowTitle : .body, strong ? TollColor.label : TollColor.label2)
        .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }
}
