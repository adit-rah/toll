import SwiftUI
import TollCore
import TollUI

/// Settings' "Turn Dusk off" (D141): a sheet of lengths while nothing is locked; while something is
/// locked, when it can be turned off, and no way in; while off, until when, with Turn on. Hidden
/// before setup and after the free nights, when Dusk is off already.
struct TurnOffRow: View {
  let model: AppModel
  @State private var choosing = false

  var body: some View {
    Group {
      switch model.turnOffRow {
      case .hidden:
        EmptyView()
      case .offer:
        Button {
          choosing = true
        } label: {
          SettingsRow(
            Copy.TurnOff.row, detail: Copy.TurnOff.rowDetail, glyph: true, symbol: .off
          ) { Chevron() }
        }
        .buttonStyle(.plain)
      case .lockedUntil(let until):
        // Reports only: it isn't a way out of the lock.
        SettingsRow(Copy.TurnOff.row, detail: Copy.TurnOff.after(Copy.time(until)), symbol: .off)
          // The line already names the row: said once.
          .accessibilityLabel(Copy.TurnOff.after(Copy.time(until)))
      case .off(let until):
        Button {
          model.turnOn()
        } label: {
          SettingsRow(
            Copy.TurnOff.isOff, detail: Copy.TurnOff.until(until, now: model.now), symbol: .off
          ) {
            Text(Copy.TurnOff.turnOn).tollType(.action, TollColor.accent)
          }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Copy.TurnOff.turnOnHint)
      }
    }
    .sheet(isPresented: $choosing) { TurnOffSheet(model: model) { choosing = false } }
  }
}

/// The lengths, each with when it's back, ticked (never colour alone); Turn off, or Cancel.
struct TurnOffSheet: View {
  let model: AppModel
  let close: () -> Void
  @State private var length: DuskOff.Length

  /// `length` is ticked to start: Tonight, unless a demo shows another (docs/renders.md).
  init(model: AppModel, length: DuskOff.Length = .tonight, close: @escaping () -> Void) {
    self.model = model
    self.close = close
    _length = State(initialValue: length)
  }
  /// Something locked since the sheet opened: said here, and nothing changes.
  @State private var refused = false

  var body: some View {
    let now = model.now
    SheetPage(height: 520, overhang: 16) {
      SheetTitle(Copy.TurnOff.title)
      SheetBody(Copy.TurnOff.body)
      // How many nights off the free nights still skip, for the length chosen (D146).
      if let line = SkipRules.sheetLine(
        length, model.state, now: now, calendar: .current, config: model.config)
      {
        Footnote(line).padding(.top, 10)
      }
      VStack(spacing: 0) {
        ForEach(DuskOff.Length.allCases, id: \.self) { option in
          if option != DuskOff.Length.allCases.first { Hairline() }
          TickRow(
            title: title(option), detail: detail(option, now: now), chosen: length == option
          ) { length = option }
        }
      }
      .padding(.top, 16)
      if refused {
        Footnote(Copy.TurnOff.cannot, symbol: .blocked).padding(.top, 12)
      }
    } actions: {
      PrimaryButton(Copy.TurnOff.turnOff) {
        if model.turnOff(length) == nil { close() } else { refused = true }
      }
      QuietButton(Copy.TurnOff.cancel, action: close)
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
    .tollHaptic(.selection, trigger: length)
  }

  private func title(_ option: DuskOff.Length) -> String {
    switch option {
    case .tonight: Copy.TurnOff.tonight
    case .week: Copy.TurnOff.week
    case .untilOn: Copy.TurnOff.untilOn
    }
  }

  private func detail(_ option: DuskOff.Length, now: Date) -> String {
    guard
      let until = TurnOffRules.until(
        option, model.state, now: now, calendar: .current, config: model.config.lock)
    else { return Copy.TurnOff.untilOnDetail }
    return Copy.TurnOff.backOn(until, now: now)
  }
}
