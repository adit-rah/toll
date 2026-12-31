#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// The small signs at the ends of rows.
  enum Signs {
    /// iPhone's signs are drawn wider than their size.
    static let ofItsPlace = 0.85
    /// They grow with the words. Beside the largest they needn't be as large.
    static func scale(_ grown: Double) -> Double { min(grown, 1.6) }
  }

  /// It opens something.
  struct Arrow: View {
    @ScaledMetric(relativeTo: .body) private var grown = 1.0
    /// iPhone's sign has this much empty at its side.
    private static let beside = 3.0

    var body: some View {
      Image(systemName: "chevron.right")
        .font(.system(size: Metrics.Row.arrow.height * Signs.scale(grown), weight: .semibold))
        .padding(.leading, -Self.beside)
        .accessibilityHidden(true)
    }
  }

  /// A row that calls, texts or opens a website says so where another has its arrow.
  struct LeavesSign: View {
    let how: Pages.Row.Leaves
    @ScaledMetric(relativeTo: .body) private var grown = 1.0

    var body: some View {
      Image(systemName: name)
        .font(.system(size: Metrics.Row.sign * Signs.ofItsPlace * Signs.scale(grown)))
        .accessibilityHidden(true)
    }

    private var name: String {
      switch how {
      case .calls: "phone"
      case .texts: "message"
      case .opensSite: "arrow.up.right"
      }
    }
  }

  /// Something is locked. No taller than the capitals beside it.
  struct Padlock: View {
    var body: some View {
      Image(systemName: "lock.fill").imageScale(.small).accessibilityHidden(true)
    }
  }

  /// Words with a small sign before them. The sign belongs to the first line, however many there are.
  struct SignedLine: View {
    enum Sign { case padlock, check }

    let sign: Sign?
    let words: Phrase
    let style: TypeStyle
    @ScaledMetric(relativeTo: .body) private var grown = 1.0

    /// A check comes to the edge of its place, a padlock doesn't.
    private var beside: Double {
      sign == .check ? Gap.lines.rawValue : Metrics.Space.close
    }

    var body: some View {
      HStack(alignment: .firstTextBaseline, spacing: beside) {
        switch sign {
        case .padlock: Padlock()
        case .check:
          let place = StageNumbers.checkInALine * Signs.scale(grown)
          Image(systemName: "checkmark")
            .font(.system(size: place * Signs.ofItsPlace, weight: .bold))
            .frame(width: place)
            .accessibilityHidden(true)
        case nil: EmptyView()
        }
        Say(words, style)
      }
    }
  }

  /// A box, and the tick in it once it's on, so it never rests on a color alone. All of it is always
  /// there, and what says that it's on fades.
  struct Tick: View {
    let on: Bool
    let context: Context
    @ScaledMetric(relativeTo: .body) private var grown = 1.0

    var body: some View {
      // Drawn at one size and made larger whole, so the tick never leaves its box.
      let scale = Signs.scale(grown)
      let shape = RoundedRectangle(
        cornerRadius: Metrics.Tick.corner * scale, style: .continuous)
      ZStack {
        shape.strokeBorder(context.palette.secondText.color, lineWidth: Metrics.Tick.line * scale)
          .shows(!on)
        shape.fill(context.palette.mainButton.color)
          .overlay {
            Image(systemName: "checkmark")
              .font(.system(size: Metrics.Tick.tick * Signs.ofItsPlace * scale, weight: .bold))
              .foregroundStyle(context.palette.onMainButton.color)
          }
          .shows(on)
      }
      .frame(width: Metrics.Tick.box * scale, height: Metrics.Tick.box * scale)
      .accessibilityHidden(true)
    }
  }

  /// A name that's heavier once it's chosen. Both are there, and one fades into the other.
  struct NameToChoose: View {
    let name: Phrase
    let chosen: Bool
    var light = TypeStyle.body
    var heavy = TypeStyle.strongName
    var alignment = Alignment.center

    var body: some View {
      ZStack(alignment: alignment) {
        Say(name, light).shows(!chosen)
        Say(name, heavy).shows(chosen)
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(name.voice)
    }
  }

  /// On is a white track with a tick in its knob, so it never rests on color. The knob holds its tick
  /// and has one place, by whether it's on.
  struct Switch: ToggleStyle {
    let context: Context

    func makeBody(configuration: Configuration) -> some View {
      let on = configuration.isOn
      Button {
        configuration.isOn.toggle()
      } label: {
        HStack(spacing: Metrics.Row.between) {
          configuration.label
          Capsule()
            .fill(on ? context.palette.mainButton.color : context.palette.outline.color)
            .overlay(alignment: on ? .trailing : .leading) {
              Circle()
                .fill(on ? context.palette.onMainButton.color : context.ink)
                .overlay {
                  Image(systemName: "checkmark")
                    .font(.system(size: Metrics.Switch.tick, weight: .bold))
                    .foregroundStyle(context.palette.mainButton.color)
                    .shows(on)
                }
                .padding(Metrics.Switch.aroundKnob)
            }
            .frame(width: Metrics.Switch.width, height: Metrics.Switch.height)
            // Where nothing may slide, it fades from the one to the other.
            .id(context.slides ? nil : on)
            .transition(.opacity.animation(.easeInOut(duration: StageNumbers.turns)))
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(Pressed())
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isToggle)
      .accessibilityAction { configuration.isOn.toggle() }
    }
  }

  extension View {
    /// Moves, comes and goes as one piece on a page that stays. What goes is gone before what comes is
    /// seen, so the words of the two are never over each other. Together they take as long as the move.
    func onePiece() -> some View {
      let goes = StageNumbers.rearranges * StageNumbers.wordsLeave
      return geometryGroup().transition(
        .asymmetric(
          insertion: .opacity.animation(
            .easeOut(duration: StageNumbers.rearranges - goes).delay(goes)),
          removal: .opacity.animation(.easeOut(duration: goes))))
    }

    /// For the part of a control that says it's chosen. It's always there, and fades in the same time
    /// whatever else moves, or is there at once on a page that's about to go.
    func shows(_ on: Bool) -> some View {
      transaction {
        $0.animation =
          $0.disablesAnimations ? nil : .turns
      } body: {
        $0.opacity(on ? 1 : 0)
      }
    }

    /// The one of several that's chosen, by the line around it. It takes no room, so choosing another
    /// moves nothing.
    func ringed(_ chosen: Bool, _ context: Context, corner: Double) -> some View {
      overlay {
        Outline(
          color: context.palette.mainButton.color, width: Metrics.ViewChoice.chosenLine,
          corner: corner
        )
        .shows(chosen)
      }
    }
  }
#endif
