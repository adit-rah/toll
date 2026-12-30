#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  struct BigTimeView: View {
    let above: Phrase
    let value: Phrase
    let below: Phrase?
    let locked: Bool
    let opens: String?
    let context: Context

    var body: some View {
      let words = VStack(alignment: .leading, spacing: Metrics.Space.tight) {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.close) {
          if locked { Padlock() }
          Say(above, .body)
        }
        // One line always: a time that breaks in two can't be read at a glance.
        Text(value.drawn(atLargeText: context.text.isAccessibility))
          .typeStyle(.hero)
          .lineLimit(1)
          .minimumScaleFactor(0.4)
          // Only width may shrink it. Left to the height too, it shrinks to a fraction.
          .fixedSize(horizontal: false, vertical: true)
        // As wide as its words and no wider: the window keeps its light clear of this box.
        // An arrow says there's more behind the time.
        if opens != nil {
          HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.snug) {
            if let below { Say(below, .body) }
            // In the words' own color, which the sky behind them chooses.
            Arrow()
          }
        } else if let below {
          Say(below, .body)
        }
      }
      let said = Reading.bigTime(above: above, value: value, below: below, opens: opens != nil)
      Group {
        if let opens {
          Button {
            context.send(.tap(opens))
          } label: {
            words
          }
          .buttonStyle(Pressed())
          .accessibilityLabel(said.label)
          .accessibilityAddTraits(.isHeader)
        } else {
          words
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(said.label)
            .accessibilityAddTraits(.isHeader)
        }
      }
    }
  }

  struct SteppersView: View {
    let steppers: [Pages.Stepper]
    let context: Context
    @State private var held = HeldStep()

    var body: some View {
      let stacked = Fit.stackSteppers(count: steppers.count, width: context.width, context.text)
      let layout =
        stacked
        ? AnyLayout(VStackLayout(spacing: Metrics.Gap.choices))
        : AnyLayout(HStackLayout(alignment: .top, spacing: Metrics.Gap.choices))
      layout {
        ForEach(steppers) { one($0) }
      }
    }

    /// The name leaves room beside it for why a time goes no further, so nothing grows or moves as it
    /// comes. The largest text says it below, in a whole sentence.
    private func one(_ stepper: Pages.Stepper) -> some View {
      let below = context.text.isAccessibility
      return VStack(alignment: .leading, spacing: Metrics.Space.tight) {
        VStack(alignment: .leading, spacing: 0) {
          HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.snug) {
            Say(stepper.name, .small).layoutPriority(1)
            if !below, let why = stepper.why {
              Spacer(minLength: 0)
              Say(why, .small).multilineTextAlignment(.trailing)
            }
          }
          Say(stepper.value, stepper.steps ? .number : .title, tabular: true)
        }
        .accessibilityElement(children: .combine)
        if stepper.steps {
          HStack(spacing: Metrics.Gap.choices) {
            step(stepper.id, "minus", -1, stepper.less, stepper.canLess)
            step(stepper.id, "plus", 1, stepper.more, stepper.canMore)
          }
          // Both as tall as the taller sign makes its own.
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, Metrics.Space.close)
        }
        if below, let why = stepper.why { Say(why, .small) }
      }
      // A time that can't be moved here has no box, so it doesn't look like one that can.
      .padding(stepper.steps ? Metrics.Card.inside : 0)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background {
        if stepper.steps { Outline(color: context.palette.cardLine.color) }
      }
    }

    private func step(
      _ id: String, _ symbol: String, _ by: Int, _ label: Phrase, _ can: Bool
    ) -> some View {
      Button {
        if held.isTap(on: label.text, at: StepsWhileHeld.seconds) { context.send(.step(id, by)) }
      } label: {
        Image(systemName: symbol)
          .fontWeight(.semibold)
          .frame(maxWidth: .infinity, minHeight: Metrics.tap, maxHeight: .infinity)
          .background(
            Outline(color: context.palette.secondButtonLine.color, corner: Metrics.Corner.control))
      }
      .buttonStyle(
        StepsWhileHeld {
          held.stepped(on: label.text, at: StepsWhileHeld.seconds)
          context.send(.step(id, by))
        }
      )
      .disabled(!can)
      .opacity(can ? 1 : StageNumbers.unavailable)
      .accessibilityLabel(label.voice)
      .cutsAsSeen()
    }
  }

  /// iPhone's own repeating button steps twice a second.
  private struct StepsWhileHeld: ButtonStyle {
    let step: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    static var seconds: Double { ProcessInfo.processInfo.systemUptime }

    func makeBody(configuration: Configuration) -> some View {
      let isHeld = configuration.isPressed && isEnabled
      Pressed().makeBody(configuration: configuration)
        .task(id: isHeld) {
          let start = Self.seconds
          while isHeld {
            try? await Task.sleep(for: .seconds(HeldStep.wait(after: Self.seconds - start)))
            if Task.isCancelled { return }
            step()
          }
        }
    }
  }

  struct TimeBarView: View {
    let bar: TimeBar
    let context: Context

    private func share(_ date: Date) -> Double {
      let whole = bar.to.timeIntervalSince(bar.from)
      return whole > 0 ? min(1, max(0, date.timeIntervalSince(bar.from) / whole)) : 0
    }

    var body: some View {
      VStack(alignment: .leading, spacing: Metrics.Space.close) {
        // At the largest text its words stand above the bar, where they can grow.
        if context.text.isAccessibility { Say(bar.label, .small) }
        GeometryReader { space in
          let width = space.size.width
          let start = share(bar.piece.start) * width
          let length = max(Metrics.tap, share(bar.piece.end) * width - start)
          ZStack(alignment: .leading) {
            box(context.palette.rowLine.color, width: width)
            if let lock = bar.lock {
              box(context.palette.cardLine.color, width: (1 - share(lock)) * width)
                .overlay {
                  Padlock().dynamicTypeSize(...DynamicTypeSize.xxLarge)
                }
                .offset(x: share(lock) * width)
            }
            box(Colors.dataFirst.color, width: length)
              .overlay {
                // Left out where it doesn't fit: half a word says nothing, and VoiceOver has it.
                ViewThatFits(in: .horizontal) {
                  if !context.text.isAccessibility {
                    Text(bar.label.text).typeStyle(.small).lineLimit(1).fixedSize()
                      .padding(.horizontal, Metrics.Space.tight)
                  }
                  Color.clear.frame(width: 0, height: 0)
                }
                .frame(width: length)
                .foregroundStyle(Colors.onMainButton.color)
                // The bar doesn't grow with the text, so neither does what's on it past this.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
              }
              .offset(x: start)
          }
        }
        .frame(height: 48)
        HStack {
          ForEach(Array(bar.marks.enumerated()), id: \.offset) { index, mark in
            if index > 0 { Spacer(minLength: Metrics.Space.tight) }
            Say(mark, .small)
          }
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Reading.sentence([bar.label] + bar.marks))
    }

    private func box(_ color: Color, width: Double) -> some View {
      RoundedRectangle(cornerRadius: Metrics.Corner.control, style: .continuous).fill(color)
        .frame(width: max(0, width))
    }
  }

  struct CountdownView: View {
    let words: Phrase
    let until: Date
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: Metrics.Space.tight) {
        Say(words, .lead)
        if context.now.now < until {
          Text(timerInterval: context.now.now...until, countsDown: true)
            .typeStyle(.number, tabular: true)
        }
      }
    }
  }
#endif
