#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  struct PageButtonView: View {
    let button: PageButton
    let context: Context
    /// Lower, for a button inside a card.
    var inCard = false
    /// Words that line up with the page's edge, such as a title's corner button.
    var flush = false

    @Environment(\.atWork) private var atWork

    /// What a page that's a little too tall takes off a button that's only words.
    @Environment(\.closedWords) private var closed

    private var height: Double {
      let full = context.night ? Metrics.HalfAsleep.button : Metrics.Button.height
      if button.kind == .words && !inCard { return max(Metrics.tap, full - closed) }
      if context.night { return Metrics.HalfAsleep.button }
      return inCard ? Metrics.Button.inCard : Metrics.Button.height
    }

    var body: some View {
      Button {
        context.send(.tap(button.id))
      } label: {
        label
          .multilineTextAlignment(link ? .leading : .center)
          .foregroundStyle(ink)
          .padding(.horizontal, flush || link ? 0 : Metrics.Button.words)
          .padding(.vertical, Metrics.Space.close)
          .frame(
            maxWidth: .infinity, minHeight: link ? Metrics.tap : height,
            alignment: link ? .leading : .center
          )
          .background { shape }
          // Over the button's edge, so its words don't move.
          .overlay(alignment: link ? .trailing : .leading) {
            let works = atWork.contains(button.id)
            Image(systemName: "progress.indicator")
              .symbolEffect(
                // One part after another stays lit. With one lit at a time the rest is too pale.
                .variableColor.cumulative, options: .repeat(.continuous), isActive: works
              )
              .foregroundStyle(ink)
              .padding(.horizontal, Metrics.Button.inside)
              // What's done in a moment never says so.
              .transaction {
                $0.disablesAnimations = false
                $0.animation =
                  works
                  ? .easeOut(duration: StageNumbers.turns).delay(StageNumbers.atWorkShows) : nil
              } body: {
                $0.opacity(works ? 1 : 0)
              }
              .accessibilityHidden(true)
            // Said in iPhone's own words.
            if works { Color.clear.accessibilityRepresentation { ProgressView() } }
          }
      }
      .buttonStyle(Pressed())
      .disabled(!button.enabled)
      .cutsAsSeen()
    }

    private var link: Bool { button.kind == .link }

    private var label: some View {
      HStack(spacing: Metrics.Space.close) {
        if button.symbol == .microphone {
          Image(systemName: "mic.fill").accessibilityHidden(true)
        }
        Say(button.label, context.night ? .lockedButton : link ? .name : .button)
          .underline(link)
      }
    }

    private var look: ButtonLook {
      ButtonLook(button.kind, enabled: button.enabled, fills: context.palette.mainButton != nil)
    }

    private var ink: Color {
      switch look.ink {
      case .words: context.ink
      case .onFill: context.palette.onMainButton.color
      case .second: context.secondInk
      case .delete: Colors.delete.color
      }
    }

    @ViewBuilder private var shape: some View {
      let corner = Metrics.Corner.button
      switch look.shape {
      case .filled:
        RoundedRectangle(cornerRadius: corner, style: .continuous)
          .fill(context.palette.mainButton?.color ?? .clear)
      case .outline: Outline(color: context.palette.secondButtonLine.color, corner: corner)
      case .delete: Outline(color: Colors.delete.color, corner: corner)
      case .bare: EmptyView()
      }
    }
  }

  extension EnvironmentValues {
    @Entry var closedWords = 0.0
    @Entry var atWork: Set<String> = []
  }

  /// The page's buttons: one under another, or two equal answers beside each other.
  struct ButtonStack: View {
    let buttons: [PageButton]
    var sideBySide = false
    let context: Context
    var inCard = false
    /// Off the gaps from one button to the next.
    var closer = 0.0

    var body: some View {
      VStack(spacing: Metrics.Gap.stackedButtons - closer) {
        if sideBySide, buttons.count > 1 {
          HStack(spacing: Metrics.Gap.stackedButtons) {
            ForEach(buttons.prefix(2)) { one($0) }
          }
          ForEach(buttons.dropFirst(2)) { one($0) }
        } else {
          ForEach(buttons) { one($0) }
        }
      }
    }

    private func one(_ button: PageButton) -> some View {
      PageButtonView(button: button, context: context, inCard: inCard).onePiece()
    }
  }
#endif
