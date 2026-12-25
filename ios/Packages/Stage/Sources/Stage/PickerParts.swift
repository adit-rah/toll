#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// iPhone's own wheel, for a time or for a day.
  struct WheelView: View {
    enum Value {
      case time(TimeOfDay)
      case day(Date, from: Date)
    }

    let id: String
    let name: Phrase
    let value: Value
    let context: Context

    private var calendar: Calendar { context.now.calendar }

    private var date: Date {
      switch value {
      case .time(let time):
        calendar.date(
          bySettingHour: time.hour, minute: time.minute, second: 0, of: context.now.now)
          ?? context.now.now
      case .day(let day, _): day
      }
    }

    private var picked: Binding<Date> {
      Binding(
        get: { date },
        set: { new in
          if case .time = value {
            let parts = calendar.dateComponents([.hour, .minute], from: new)
            context.send(.time(id, TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)))
          } else {
            context.send(.day(id, new))
          }
        })
    }

    var body: some View {
      wheel
        .labelsHidden()
        .environment(\.calendar, calendar)
        .environment(\.timeZone, calendar.timeZone)
        // The wheel's words are iPhone's, so it's told which page they're on.
        .colorScheme(context.light == .paper ? .light : .dark)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(name.voice)
    }

    @ViewBuilder private var wheel: some View {
      let picker = Group {
        if case .day(_, let from) = value {
          DatePicker(name.text, selection: picked, in: from..., displayedComponents: .date)
        } else {
          DatePicker(name.text, selection: picked, displayedComponents: .hourAndMinute)
        }
      }
      #if os(iOS)
        picker.datePickerStyle(.wheel)
      #else
        picker
      #endif
    }
  }

  /// Bars that move while the microphone is on. They hold still with Reduce Motion.
  struct ListeningView: View {
    let words: Phrase
    let context: Context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
      let still = reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
      VStack(spacing: 20) {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: still)) { time in
          let phase = still ? 0 : time.date.timeIntervalSinceReferenceDate * 4
          HStack(spacing: 5) {
            ForEach(Array(StageNumbers.waveform.enumerated()), id: \.offset) { index, height in
              Capsule().fill(Colors.dataFirst.color)
                .frame(width: 6, height: height * (0.75 + 0.25 * cos(phase + Double(index))))
            }
          }
          .frame(height: StageNumbers.waveform.max() ?? 0)
        }
        .accessibilityHidden(true)
        HStack(spacing: 8) {
          Circle().fill(Colors.dataFirst.color).frame(width: 8, height: 8)
            .accessibilityHidden(true)
          Say(words, .small)
        }
      }
      .frame(maxWidth: .infinity)
    }
  }

  /// How far through a few cards someone is.
  struct DashesView: View {
    let done: Int
    let count: Int
    let spoken: Phrase
    let context: Context

    var body: some View {
      HStack(spacing: 6) {
        ForEach(0..<max(1, count), id: \.self) { index in
          Capsule()
            .fill(index < done ? context.ink : context.palette.cardLine.color)
            .frame(height: 4)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(spoken.voice)
    }
  }

  struct StepsView: View {
    let steps: [Phrase]
    let context: Context
    @ScaledMetric(relativeTo: .subheadline) private var badge = 24.0

    var body: some View {
      VStack(spacing: Metrics.Gap.choices) {
        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
          let layout =
            context.text.isAccessibility
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 16))
          layout {
            Say(Phrase("\(index + 1)"), .small)
              .foregroundStyle(context.behind)
              .frame(minWidth: badge, minHeight: badge)
              .background(Circle().fill(context.ink))
            Say(step, .body)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(Metrics.Card.inside)
          .background(Outline(color: context.palette.cardLine.color))
          .accessibilityElement(children: .combine)
        }
      }
    }
  }

  struct BulletsView: View {
    let lines: [Phrase]

    var body: some View {
      VStack(alignment: .leading, spacing: 8) {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("•").typeStyle(.body).accessibilityHidden(true)
            Say(line, .body)
          }
        }
      }
    }
  }
#endif
