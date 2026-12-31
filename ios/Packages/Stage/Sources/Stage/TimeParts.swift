#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// A large time, number or length, on one line, with what it counts at half its size. Read out by
  /// whoever holds it.
  struct BigNumberText: View {
    let phrase: Phrase
    let style: TypeStyle
    /// Digits as wide as each other, for one that changes in place.
    let tabular: Bool
    @ScaledMetric private var size: CGFloat
    /// Digits as wide as each other leave more room around a 1, so all of them stand a little closer.
    private static let closer = 0.02
    /// A line no taller than its own letters isn't drawn as low as one a little taller, so the lift
    /// they share takes these digits too high by this much of their size. Measured in renders.
    private static let tooHigh = 0.035
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.legibilityWeight) private var legibility

    init(_ phrase: Phrase, _ style: TypeStyle, tabular: Bool = false) {
      (self.phrase, self.style, self.tabular) = (phrase, style, tabular)
      _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.scalesWith.textStyle)
    }

    var body: some View {
      let words = phrase.drawn(atLargeText: textSize.isAccessibilitySize)
      Text(drawn(words))
        .typeStyle(style, tabular: tabular)
        // One line always: a time that breaks in two can't be read at a glance.
        .lineLimit(1)
        .minimumScaleFactor(0.4)
        // Only width may shrink it. Left to the height too, it shrinks to a fraction.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, -size * BigNumber.toTheLeft(words, tabular: tabular))
        .offset(y: style.lineHeight > style.size ? 0 : size * Self.tooHigh)
        .contentTransition(.opacity)
        .geometryGroup()
    }

    private func drawn(_ words: String) -> AttributedString {
      let bold = legibility == .bold
      func font(_ size: Double) -> Font {
        let font: Font =
          LookFonts.register()
          ? .custom(style.face(boldText: bold), fixedSize: size) : .system(size: size)
        return tabular ? font.monospacedDigit() : font
      }
      return BigNumber.pieces(words).reduce(into: AttributedString()) { whole, piece in
        if piece.before > 0 {
          // A space of just that width: our font's is a quarter of its size.
          var space = AttributedString("\u{a0}")
          space.font = font(size * piece.before * 4)
          space.tracking = 0
          whole += space
        }
        let share = piece.isUnit ? TypeStyle.unit.size : 1
        var part = AttributedString(piece.text)
        part.font = font(size * share)
        // Small letters set as close as large numbers would run together.
        part.tracking = piece.isUnit ? 0 : size * (style.tracking - (tabular ? Self.closer : 0))
        whole += part
      }
    }
  }

  /// A small line, one time or number, a small line. On Tonight it stands in the sky. On any other page
  /// the number is the size of the ones that can be changed.
  struct BigTimeView: View {
    let above: Phrase
    let value: Phrase
    let below: Phrase?
    let locked: Bool
    let opens: String?
    let context: Context

    var body: some View {
      let said = Reading.bigTime(above: above, value: value, below: below, opens: opens != nil)
      Group {
        if let opens {
          Button {
            context.send(.tap(opens))
          } label: {
            words
          }
          .buttonStyle(Pressed())
        } else {
          words.accessibilityElement(children: .ignore)
        }
      }
      .accessibilityLabel(said.label)
      .accessibilityAddTraits(.isHeader)
    }

    // As wide as its words and no wider: the window keeps its light clear of this box.
    private var words: some View {
      let home = context.layout == .home
      let number: TypeStyle = home ? .hero : .number
      let last: TypeStyle = home ? .lead : .small
      return VStack(alignment: .leading, spacing: 0) {
        // The lock belongs to the first line, however many there are.
        HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.close) {
          if locked { Padlock() }
          Say(above, .caption)
        }
        BigNumberText(value, number).under(.caption, by: .label, as: number)
        // An arrow says there's more behind the time.
        if below != nil || opens != nil {
          HStack(spacing: Metrics.Space.close) {
            if let below { Say(below, last) }
            if opens != nil { Arrow() }
          }
          .under(number, by: .label, as: last)
          // On the sky every word has the one color that reads there.
          .foregroundStyle(
            home && !context.night ? AnyShapeStyle(.foreground) : AnyShapeStyle(context.secondInk))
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
        ? AnyLayout(
          VStackLayout(spacing: Gap.introduces.between(0, TypeStyle.small.empty(at: context.text))))
        : AnyLayout(HStackLayout(alignment: .top, spacing: Metrics.Stepper.apart))
      layout {
        ForEach(steppers) { one($0) }
      }
    }

    /// The name leaves room beside it for why a time goes no further, so nothing grows or moves as it
    /// comes. The largest text says it below, in a whole sentence.
    private func one(_ stepper: Pages.Stepper) -> some View {
      let below = context.text.isAccessibility
      return VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: 0) {
          HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.snug) {
            Say(stepper.name, .small).layoutPriority(1)
            if !below, let why = stepper.why {
              Spacer(minLength: 0)
              Say(why, .small).multilineTextAlignment(.trailing)
            }
          }
          .foregroundStyle(context.secondInk)
          BigNumberText(stepper.value, .number, tabular: stepper.steps)
            .under(.small, by: .label, as: .number)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
          Reading.sentence([stepper.name, below ? nil : stepper.why, stepper.value]))
        if stepper.steps {
          HStack(spacing: Metrics.Stepper.between) {
            step(stepper.id, "minus", -1, stepper.less, stepper.canLess)
            step(stepper.id, "plus", 1, stepper.more, stepper.canMore)
          }
          .under(.number, by: .words, as: nil)
        }
        if below, let why = stepper.why {
          Say(why, .small).padding(.top, Metrics.Space.near)
            .foregroundStyle(context.secondInk)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func step(
      _ id: String, _ symbol: String, _ by: Int, _ label: Phrase, _ can: Bool
    ) -> some View {
      Button {
        if held.isTap(on: label.text, at: StepsWhileHeld.seconds) { context.send(.step(id, by)) }
      } label: {
        StepSign(symbol: symbol)
          .frame(maxWidth: .infinity, minHeight: Metrics.Stepper.button)
          .blockFill(context, corner: Metrics.Stepper.corner)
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
    }
  }

  private struct StepSign: View {
    let symbol: String
    @ScaledMetric(relativeTo: .title2) private var grown = 1.0

    /// How large iPhone's sign is where its lines are as long as those of the letter.
    private static let size = 17.0

    var body: some View {
      Image(systemName: symbol).font(.system(size: Self.size * grown, weight: .semibold))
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

  struct CountdownView: View {
    let words: Phrase
    let until: Date
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Say(words, .lead)
        if context.now.now < until {
          Text(timerInterval: context.now.now...until, countsDown: true)
            .typeStyle(.number, tabular: true)
            .under(.lead, by: .label, as: .number)
        }
      }
    }
  }
#endif
