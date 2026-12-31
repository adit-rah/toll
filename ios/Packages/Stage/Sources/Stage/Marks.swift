#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// It opens something.
  struct Arrow: View {
    var body: some View {
      Image(systemName: "chevron.right").imageScale(.small).fontWeight(.semibold)
        .accessibilityHidden(true)
    }
  }

  /// A row that calls, texts or opens a website says so where another has its arrow.
  struct LeavesSign: View {
    let how: Pages.Row.Leaves

    var body: some View {
      Image(systemName: name).accessibilityHidden(true)
    }

    private var name: String {
      switch how {
      case .calls: "phone"
      case .texts: "message"
      case .opensSite: "arrow.up.right"
      }
    }
  }

  /// Something is locked.
  struct Padlock: View {
    var body: some View { Image(systemName: "lock.fill").accessibilityHidden(true) }
  }

  /// What's chosen, so it never rests on a line or a color alone. The tick is always there, and fades.
  struct Tick: View {
    enum Holder: String { case square, circle }
    let on: Bool
    var holder: Holder?

    var body: some View {
      ZStack {
        if let holder { Image(systemName: holder.rawValue) }
        Image(systemName: holder.map { "checkmark.\($0.rawValue).fill" } ?? "checkmark")
          .fontWeight(holder == nil ? .bold : nil)
          .shows(on)
      }
      .imageScale(holder == nil ? .medium : .large)
      .accessibilityHidden(true)
    }
  }

  /// A name that's heavier once it's chosen. Both are there, and one fades into the other.
  struct NameToChoose: View {
    let name: Phrase
    let chosen: Bool

    var body: some View {
      ZStack {
        Say(name, .body).shows(!chosen)
        Say(name, .name).shows(chosen)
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
            .fill(on ? context.ink : context.palette.outline.color)
            .overlay(alignment: on ? .trailing : .leading) {
              Circle()
                .fill(on ? context.behind : context.ink)
                .overlay {
                  Tick(on: on).font(.system(size: Metrics.Switch.tick)).foregroundStyle(context.ink)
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

    /// The outline of something to choose, and the thicker one over it once it's chosen.
    func outlined(
      chosen: Bool, _ context: Context, corner: Double = Metrics.Corner.card, line: Color? = nil
    ) -> some View {
      overlay {
        Outline(color: line ?? context.palette.outline.color, corner: corner)
        Outline(
          color: context.palette.text.color, width: Metrics.Card.chosenLine, corner: corner
        )
        .shows(chosen)
      }
    }
  }
#endif
