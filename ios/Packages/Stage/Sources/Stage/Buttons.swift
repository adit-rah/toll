#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  struct PageButtonView: View {
    let button: PageButton
    let context: Context
    /// Words that line up with the page's edge, such as a title's corner button.
    var flush = false

    @Environment(\.atWork) private var atWork

    /// What a page that's a little too tall takes off a button that's only words.
    @Environment(\.closedWords) private var closed

    private var height: Double {
      let full = context.night ? Metrics.HalfAsleep.button : Metrics.Button.height
      return button.kind == .words ? max(Metrics.tap, full - closed) : full
    }

    /// Over its words and under them, so that one with two lines has as much room as one with one.
    private var around: Double {
      let line = (context.night ? TypeStyle.lockedButton : .button).lineHeight
      return button.kind == .words
        ? (Metrics.tap - line) / 2
        : context.text.isAccessibility ? Self.atLargeText : (Metrics.Button.height - line) / 2
    }

    private static let atLargeText = 26.0

    var body: some View {
      Button {
        context.send(.tap(button.id))
      } label: {
        label
          .multilineTextAlignment(.center)
          .foregroundStyle(ink)
          .padding(.horizontal, flush ? 0 : Metrics.Button.words)
          .padding(.vertical, around)
          .frame(maxWidth: .infinity, minHeight: height)
          .background { shape }
          // Over the button's edge, so its words don't move.
          .overlay(alignment: .leading) {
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
    }

    private var label: some View {
      HStack(spacing: Metrics.Space.close) {
        if button.symbol == .microphone {
          Image(systemName: "mic.fill").accessibilityHidden(true)
        }
        Say(button.label, context.night ? .lockedButton : .button)
      }
    }

    private var look: ButtonLook {
      ButtonLook(button.kind, enabled: button.enabled)
    }

    private var ink: Color {
      switch look.ink {
      case .words: context.ink
      case .onFill: context.palette.onMainButton.color
      case .second: context.secondInk
      case .delete: Colors.delete.color
      }
    }

    private var shape: some View {
      let fill =
        switch look.shape {
        case .filled: context.palette.mainButton.color
        case .quiet: context.palette.block.color
        case .bare: Color.clear
        }
      return RoundedRectangle(cornerRadius: Metrics.Block.corner, style: .continuous).fill(fill)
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
    /// Off the gaps from one button to the next.
    var closer = 0.0

    var body: some View {
      VStack(spacing: Gap.blocks.rawValue - closer) {
        if sideBySide, buttons.count > 1 {
          HStack(spacing: Gap.blocks.rawValue) {
            ForEach(buttons.prefix(2)) { one($0) }
          }
          ForEach(buttons.dropFirst(2)) { one($0) }
        } else {
          ForEach(buttons) { one($0) }
        }
      }
    }

    private func one(_ button: PageButton) -> some View {
      PageButtonView(button: button, context: context).onePiece()
    }
  }
#endif
