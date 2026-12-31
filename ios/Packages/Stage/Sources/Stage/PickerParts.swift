#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// iPhone's own wheel, for a time or for a day.
  struct WheelView: View {
    enum Value {
      case time(TimeOfDay, within: TimeLimits?)
      case day(Date, from: Date)
    }

    let id: String
    let name: Phrase
    let value: Value
    let context: Context

    /// Counts the times the wheel was spun past a limit, so it's built again where it stopped.
    @State private var stops = 0

    /// A wheel of times is about the clock and not about a day, so it's read where no hour is skipped.
    private var calendar: Calendar {
      var calendar = context.now.calendar
      if case .time = value { calendar.timeZone = WheelTime.zone }
      return calendar
    }

    private var date: Date {
      switch value {
      case .time(let time, let limits): WheelTime.date(limits?.nearest(time) ?? time)
      case .day(let day, _): day
      }
    }

    private var limits: TimeLimits? {
      if case .time(_, let limits) = value { limits } else { nil }
    }

    /// The page holds what the wheel shows, also after a limit has moved past it.
    private func keep() {
      guard case .time(let time, let limits?) = value, limits.nearest(time) != time else { return }
      context.send(.spun(id, to: time, within: limits))
    }

    private var picked: Binding<Date> {
      Binding(
        get: { date },
        set: { new in
          if case .time = value {
            let spun = WheelTime.time(new)
            let sends = PageInput.spun(id, to: spun, within: limits)
            if sends != .time(id, spun) { stops += 1 }
            context.send(sends)
          } else {
            context.send(.day(id, new))
          }
        })
    }

    var body: some View {
      wheel
        .id(stops)
        .onChange(of: limits, initial: true) { keep() }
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

    private static let betweenBars = 5.0

    var body: some View {
      let still = reduceMotion || ProcessInfo.processInfo.isLowPowerModeEnabled
      VStack(spacing: Metrics.Space.apart) {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: still)) { time in
          let phase = still ? 0 : time.date.timeIntervalSinceReferenceDate * 4
          HStack(spacing: Self.betweenBars) {
            ForEach(Array(StageNumbers.waveform.enumerated()), id: \.offset) { index, height in
              Capsule().fill(Colors.dataFirst.color)
                .frame(width: 6, height: height * (0.75 + 0.25 * cos(phase + Double(index))))
            }
          }
          .frame(height: StageNumbers.waveform.max() ?? 0)
        }
        .accessibilityHidden(true)
        HStack(spacing: Metrics.Space.close) {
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

    private static let tall = 4.0

    var body: some View {
      HStack(spacing: Metrics.Space.snug) {
        ForEach(0..<max(1, count), id: \.self) { index in
          Capsule()
            .fill(index < done ? context.ink : context.palette.outline.color)
            .frame(height: Self.tall)
        }
      }
      // They're too small to find by touch. The padding is taken back, so nothing moves.
      .padding(.vertical, (Metrics.tap - Self.tall) / 2)
      .contentShape(Rectangle())
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(spoken.voice)
      .padding(.vertical, -(Metrics.tap - Self.tall) / 2)
    }
  }

  /// Plain numbered lines: nothing here is to be tapped, so nothing looks like a button.
  struct StepsView: View {
    let steps: [Phrase]
    let context: Context
    @ScaledMetric(relativeTo: .body) private var number = 24.0

    var body: some View {
      VStack(alignment: .leading, spacing: Gap.words.between(.body, .body, context.text)) {
        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
          HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.close) {
            Say(Phrase("\(index + 1)."), .body)
              .foregroundStyle(context.secondInk)
              .frame(minWidth: number, alignment: .leading)
            Say(step, .body)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityElement(children: .combine)
        }
      }
    }
  }

  struct BulletsView: View {
    let lines: [Phrase]
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: Gap.label.between(.body, .body, context.text)) {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
          HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.close) {
            Text("•").typeStyle(.body).foregroundStyle(context.secondInk)
              .accessibilityHidden(true)
            Say(line, .body)
          }
        }
      }
    }
  }
#endif
