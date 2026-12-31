#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// Views to choose from. The chosen one has the thicker line around it, and its name is heavier.
  struct WindowChoicesView: View {
    let id: String
    let choices: [WindowChoice]
    let chosen: WindowID?
    let showing: WindowShowing
    let context: Context

    private static let small = CGSize(width: 52, height: 60)

    var body: some View {
      if showing == .strip {
        ScrollView(.horizontal) {
          HStack(spacing: Metrics.ViewChoice.between) {
            ForEach(choices) { choice in
              button(choice) {
                picture(choice).frame(width: Self.small.width, height: Self.small.height)
              }
            }
          }
        }
        .scrollIndicators(.hidden)
      } else {
        let columns = Fit.windowColumns(showing, context.text)
        LazyVGrid(
          columns: Array(
            repeating: GridItem(
              .flexible(), spacing: Metrics.ViewChoice.between, alignment: .topLeading),
            count: columns),
          alignment: .leading,
          spacing: showing == .pictures
            ? Metrics.ViewChoice.between
            : Gap.introduces.between(TypeStyle.small.empty(at: context.text), 0)
        ) {
          ForEach(choices) { choice in
            button(choice) {
              VStack(alignment: .leading, spacing: 0) {
                picture(choice)
                  .aspectRatio(
                    Metrics.ViewChoice.width / Metrics.ViewChoice.height, contentMode: .fit
                  )
                  .frame(maxWidth: columns == 1 ? Metrics.ViewChoice.width * 2 : nil)
                if showing != .pictures {
                  names(choice).padding(
                    .top, Gap.blocks.between(0, TypeStyle.small.empty(at: context.text)))
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            }
          }
        }
      }
    }

    private func picture(_ choice: WindowChoice) -> some View {
      let parts = context.now.calendar.dateComponents([.hour, .minute], from: context.now.now)
      let time = TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      let corner = Metrics.ViewChoice.corner
      return context.window(.window(choice.id, at: time), false, [], [])
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay { Outline(color: context.palette.outline.color, corner: corner) }
        .ringed(choice.id == chosen, context, corner: corner)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func names(_ choice: WindowChoice) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        if let detail = choice.detail {
          Say(choice.name, .smallHeading)
          Say(detail, .small).under(.smallHeading).foregroundStyle(context.secondInk)
        } else if choices.contains(where: { $0.detail != nil }) {
          Say(choice.name, .smallHeading)
        } else {
          NameToChoose(
            name: choice.name, chosen: choice.id == chosen, light: .small, heavy: .smallHeading,
            alignment: .leading)
        }
      }
      .multilineTextAlignment(.leading)
    }

    private func button(_ choice: WindowChoice, @ViewBuilder label: () -> some View) -> some View {
      Button {
        context.send(.choose(id, choice.id.rawValue))
      } label: {
        label()
      }
      .buttonStyle(Pressed())
      .accessibilityLabel(Reading.sentence([choice.name, choice.detail]))
      .accessibilityAddTraits(choice.id == chosen ? .isSelected : [])
    }
  }

  /// A friend's window as it hangs in the app, as wide as it's tall.
  struct Hung: View {
    let window: FriendWindow
    let context: Context

    var body: some View {
      context.window(.friend(window), false, [], []).aspectRatio(1, contentMode: .fit)
    }

    /// From one to the next.
    static let between = 17.0
  }

  struct FriendTilesView: View {
    let tiles: [FriendTile]
    let context: Context

    var body: some View {
      LazyVGrid(
        columns: Array(
          repeating: GridItem(.flexible(), spacing: Hung.between, alignment: .top),
          count: Fit.friendColumns(context.text)),
        spacing: Gap.introduces.between(TypeStyle.small.empty(at: context.text), 0)
      ) {
        ForEach(tiles) { tile in
          Button {
            context.send(.tap(tile.id.uuidString))
          } label: {
            VStack(alignment: .leading, spacing: 0) {
              Hung(window: tile.window, context: context).frame(maxWidth: Self.widest)
              TwoLines(
                name: tile.name, detail: tile.detail, look: LinesLook(strong: true, night: false),
                context: context
              )
              .padding(.top, Gap.blocks.between(0, TypeStyle.name.empty(at: context.text)))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(Pressed())
          .accessibilityLabel(Reading.sentence([tile.name, tile.detail]))
        }
      }
    }

    /// One across, it's no larger than two would be.
    private static let widest = 200.0
  }

  struct Held: ViewModifier {
    let hold: PageButton?
    let context: Context

    func body(content: Content) -> some View {
      if let hold {
        content.contentShape(Rectangle()).onLongPressGesture { context.send(.tap(hold.id)) }
          .accessibilityAction(named: Text(hold.label.text)) { context.send(.tap(hold.id)) }
      } else {
        content
      }
    }
  }

  struct FramedView: View {
    let windows: [FriendWindow]
    let context: Context

    private static let widest = 200.0

    var body: some View {
      HStack(spacing: Hung.between) {
        ForEach(Array(windows.enumerated()), id: \.offset) { _, window in
          Hung(window: window, context: context).frame(maxWidth: Self.widest)
        }
      }
      .frame(maxWidth: .infinity)
    }
  }

  /// A window with no frame, large, as it would be shared.
  struct PreviewView: View {
    let id: WindowID
    let moves: Bool
    let context: Context

    private static let shared = CGSize(width: 324, height: 576)
    private static let tall = 386.0

    var body: some View {
      // Drawn at the size it's shared at and made small, so the two are the same picture.
      ZStack(alignment: .bottom) {
        context.window(.shared(id), moves, [], [])
        ShareMark()
      }
      .frame(width: Self.shared.width, height: Self.shared.height)
      .scaleEffect(Self.tall / Self.shared.height)
      .frame(width: Self.shared.width * Self.tall / Self.shared.height, height: Self.tall)
      .clipShape(RoundedRectangle(cornerRadius: Metrics.Corner.picture, style: .continuous))
      .frame(maxWidth: .infinity)
    }
  }

  /// The window of a page that's about one, as large as the room left for it.
  struct WindowInRoom: View {
    let picture: Page.Picture
    let context: Context

    var body: some View {
      Color.clear.overlay {
        GeometryReader { space in
          if let tall = Fit.windowInRoom(space.size.height) {
            context.window(picture, false, [], [])
              .frame(width: space.size.width, height: tall)
              .clipShape(RoundedRectangle(cornerRadius: Metrics.Corner.picture, style: .continuous))
              .frame(maxHeight: .infinity)
          }
        }
      }
      .accessibilityHidden(true)
    }
  }
#endif
