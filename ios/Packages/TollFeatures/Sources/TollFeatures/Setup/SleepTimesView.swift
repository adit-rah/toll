import SwiftUI
import TollCore
import TollUI

/// Your sleep (#144): found in Health ("You usually fall asleep around 11:20 pm and wake around
/// 7:10 am") or asked, on the same screen. Drawn moon to sun; both ends change on their rows, and
/// Fri and Sat nights get their own when they differ. Shared by onboarding and the one-time flow.
struct SleepTimesStep: View {
  @Bindable var draft: FitDraft
  let next: () -> Void

  var body: some View {
    SetupPage(title: title) {
      if let picture = NightPicture(.everyDay(draft.window), now: Date(), calendar: .current) {
        NightPictureView(picture: picture).padding(.top, 24)
      }
      SleepTimesCard(draft: draft).padding(.top, 20)
      // Health's tile on the times it found, so found and asked differ without the words (#76).
      Footnote(note, symbol: draft.estimate == nil ? nil : .health)
        .padding(.top, TollSpacing.underCard)
    } actions: {
      PrimaryButton(Copy.Setup.continue, action: next)
        .disabled(!draft.schedule.isValid)
    }
  }

  /// What Health said, not what the rows now hold: the rows and the picture show those.
  private var title: String {
    guard let usual = draft.estimate?.usual else { return Copy.Fit.ask }
    return Copy.Fit.found(asleep: Copy.time(usual.asleep), wake: Copy.time(usual.wake))
  }

  /// One sentence (D152): the rows already say Fri and Sat nights when they're apart.
  private var note: String {
    guard let estimate = draft.estimate else {
      return draft.health ? Copy.Fit.askAfterHealth : Copy.Fit.askNote
    }
    return Copy.Fit.foundNote(estimate.nights)
  }
}

/// Falling asleep and waking, each with its glyph and a time, and Fri and Sat nights apart when
/// they differ. A change shows at once in the picture above.
struct SleepTimesCard: View {
  @Bindable var draft: FitDraft

  var body: some View {
    Card {
      TimeRow(
        title: Copy.Fit.fallAsleep, detail: weeknights, symbol: .sleep, time: draft.asleep
      ) { draft.asleep = $0 }
      TimeRow(title: Copy.Fit.wakeUp, detail: weeknights, symbol: .sun, time: draft.wake) {
        draft.wake = $0
      }
      CardRow(Copy.Setup.differentOnWeekends, size: .list) {
        IconTile(.weekends, accent: false)
      } trailing: {
        Toggle(Copy.Setup.differentOnWeekends, isOn: $draft.weekendsDiffer)
          .labelsHidden()
          .tint(TollColor.accentFill)
      }
      if draft.weekendsDiffer {
        TimeRow(
          title: Copy.Fit.fallAsleep, detail: Copy.Setup.weekendNights, symbol: .sleep,
          time: draft.weekendAsleep
        ) { draft.weekendAsleep = $0 }
        TimeRow(
          title: Copy.Fit.wakeUp, detail: Copy.Setup.weekendNights, symbol: .sun,
          time: draft.weekendWake
        ) { draft.weekendWake = $0 }
      }
    }
    .animation(Motion.stateChange, value: draft.weekendsDiffer)
  }

  private var weeknights: String? { draft.weekendsDiffer ? Copy.Setup.weeknights : nil }
}

/// A time on a row: a button with the time that opens Apple's wheel beside it, read out with the
/// row's title.
struct TimeRow: View {
  let title: String
  var detail: String?
  let symbol: TollSymbol
  let time: ClockTime
  let set: (ClockTime) -> Void

  var body: some View {
    CardRow(title, detail: detail, size: .list) {
      IconTile(symbol)
    } trailing: {
      TimeButton(
        title: [title, detail].compactMap { $0 }.joined(separator: ", "), time: time, set: set)
    }
  }
}

/// The time in a 44 pt rounded box; a tap opens Apple's time wheel in a popover. Apple's compact
/// picker it replaces was 36 pt tall and read to VoiceOver as "Time Picker", with its title said
/// twice on the group around it (D139); this reads as the title and the time.
private struct TimeButton: View {
  let title: String
  let time: ClockTime
  let set: (ClockTime) -> Void
  @State private var editing = false

  var body: some View {
    Button {
      editing = true
    } label: {
      Text(Copy.time(time))
        .tollType(.bar, TollColor.label)
        .monospacedDigit()
        .padding(.horizontal, 12)
        .frame(minHeight: TollSpacing.minTapTarget)
        .background(
          TollColor.surfaceRaised, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityValue(Copy.time(time))
    .popover(isPresented: $editing) {
      DatePicker(title, selection: clockBinding(time, set), displayedComponents: .hourAndMinute)
        .datePickerStyle(.wheel)
        .labelsHidden()
        .padding(12)
        .presentationCompactAdaptation(.popover)
    }
  }
}

/// A time picker works in dates; the model in wall-clock times.
func clockBinding(_ time: ClockTime, _ set: @escaping (ClockTime) -> Void) -> Binding<Date> {
  Binding(
    get: {
      Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: Date())
        ?? Date()
    },
    set: { date in
      let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
      set(ClockTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0))
    })
}
