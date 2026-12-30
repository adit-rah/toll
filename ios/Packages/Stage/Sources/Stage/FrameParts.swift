#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// The shapes a window's frame can be, two across.
  struct ShapesView: View {
    let id: String
    let choices: [Choice]
    let chosen: WindowLook.Shape
    let context: Context

    var body: some View {
      LazyVGrid(
        columns: Array(
          repeating: GridItem(.flexible(), spacing: Metrics.Gap.choices),
          count: context.text.isAccessibility ? 1 : 2),
        spacing: Metrics.Gap.choices
      ) {
        ForEach(choices) { choice in
          let picked = choice.id == chosen.rawValue
          Button {
            context.send(.choose(id, choice.id))
          } label: {
            NameToChoose(name: choice.name, chosen: picked)
              .multilineTextAlignment(.center)
              .padding(Metrics.Space.close)
              .frame(maxWidth: .infinity, minHeight: Metrics.tap)
              .outlined(chosen: picked, context, corner: Metrics.Corner.control)
          }
          .buttonStyle(Pressed())
          .accessibilityAddTraits(picked ? .isSelected : [])
        }
      }
    }
  }

  /// The frame's colors. The chosen one has a ring, so it never rests on color alone.
  struct FrameColorsView: View {
    let id: String
    let colors: [FrameColor]
    let chosen: WindowLook.Frame
    let context: Context

    /// Room for the ring.
    private static let aroundColor = 7.0

    var body: some View {
      HStack(spacing: 0) {
        ForEach(colors, id: \.frame) { one in
          let picked = one.frame == chosen
          Button {
            context.send(.choose(id, one.frame.rawValue))
          } label: {
            Circle().fill(Self.color(one.frame))
              .padding(Self.aroundColor)
              .overlay {
                Circle().strokeBorder(context.ink, lineWidth: Metrics.Card.chosenLine)
                  .padding(Metrics.Space.hair)
                  .shows(picked)
              }
              .frame(width: Metrics.tap, height: Metrics.tap)
          }
          .buttonStyle(Pressed())
          .frame(maxWidth: .infinity)
          .accessibilityLabel(one.name.voice)
          .accessibilityAddTraits(picked ? .isSelected : [])
        }
      }
    }

    private static func color(_ frame: WindowLook.Frame) -> Color {
      switch frame {
      case .night: Colors.frameNight.color
      case .white: Colors.frameWhite.color
      case .wood: Colors.frameWood.color
      case .blue: Colors.frameBlue.color
      case .red: Colors.frameRed.color
      case .green: Colors.frameGreen.color
      }
    }
  }

  /// A link as it will look in a message: the window, then its two lines.
  struct LinkPreviewView: View {
    let window: FriendWindow
    let title: Phrase
    let detail: Phrase
    let context: Context

    var body: some View {
      VStack(spacing: 0) {
        context.window(.friend(window), false, [], [])
          .frame(width: 128, height: 152)
          .cutsAsSeen()
          .padding(.bottom, Metrics.Space.medium)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 0) {
          Say(title, .name)
          Say(detail, .small)
        }
        .padding(Metrics.Card.inside)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
          UnevenRoundedRectangle(
            bottomLeadingRadius: Metrics.Corner.card, bottomTrailingRadius: Metrics.Corner.card,
            style: .continuous
          )
          .fill(context.palette.rowLine.color))
      }
      .accessibilityElement(children: .combine)
    }
  }

  /// A heading and rows inside one outline.
  struct GroupView: View {
    let title: Phrase
    let rows: [Promises.Row]
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: Metrics.Space.tight) {
        Say(title, .lead).accessibilityAddTraits(.isHeader)
        RowsView(rows: rows, context: context)
      }
      .padding(.horizontal, Metrics.Card.inside)
      .padding(.top, Metrics.Card.inside)
      .padding(.bottom, Metrics.Space.tight)
      .background(Outline(color: context.palette.cardLine.color))
    }
  }
#endif
