#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  struct WindowChoicesView: View {
    let id: String
    let choices: [WindowChoice]
    let chosen: WindowID?
    let showing: WindowShowing
    let context: Context

    /// Side by side they're a little further apart than a list's. In a list each has its own card.
    private static let between = 10.0
    private static let inside = 13.0

    var body: some View {
      let columns = Fit.windowColumns(
        count: choices.count, anyDetail: choices.contains { $0.detail != nil }, showing: showing,
        context.text)
      if showing == .strip {
        ScrollView(.horizontal) {
          HStack(spacing: Metrics.Gap.choices) {
            ForEach(choices) { small($0) }
          }
        }
        .scrollIndicators(.hidden)
      } else if columns == 1 {
        VStack(spacing: Metrics.Gap.choices) {
          ForEach(choices) { row($0) }
        }
      } else {
        LazyVGrid(
          columns: Array(
            repeating: GridItem(.flexible(), spacing: Self.between, alignment: .top), count: columns
          ),
          spacing: Metrics.Gap.twoCards
        ) {
          ForEach(choices) { tile($0) }
        }
      }
    }

    private func picture(_ window: WindowID) -> some View {
      let parts = context.now.calendar.dateComponents([.hour, .minute], from: context.now.now)
      let time = TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      return context.window(.window(window, at: time), false, [], [])
        .clipShape(RoundedRectangle(cornerRadius: Metrics.Corner.control, style: .continuous))
        .cutsAsSeen()
        .accessibilityHidden(true)
    }

    private func names(_ choice: WindowChoice) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        Say(choice.name, .name)
        if let detail = choice.detail { Say(detail, .small) }
      }
      .multilineTextAlignment(.leading)
    }

    private func small(_ choice: WindowChoice) -> some View {
      button(choice) {
        picture(choice.id)
          .frame(width: 52, height: 60)
          .outlined(chosen: choice.id == chosen, context, corner: Metrics.Corner.control)
      }
    }

    private func row(_ choice: WindowChoice) -> some View {
      button(choice) {
        let layout =
          context.text.isAccessibility
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: Metrics.Space.close))
          : AnyLayout(HStackLayout(spacing: Metrics.Space.medium))
        layout {
          picture(choice.id).frame(width: 90, height: 120)
          // The tick stands beside the name at every size.
          HStack(
            alignment: context.text.isAccessibility ? .firstTextBaseline : .center,
            spacing: Metrics.Row.between
          ) {
            names(choice)
            if !context.text.isAccessibility { Spacer(minLength: 0) }
            Tick(on: choice.id == chosen)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Self.inside)
        .outlined(chosen: choice.id == chosen, context, corner: Metrics.Corner.control)
      }
    }

    private func tile(_ choice: WindowChoice) -> some View {
      button(choice) {
        VStack(alignment: .leading, spacing: Metrics.Space.close) {
          picture(choice.id)
            .aspectRatio(0.72, contentMode: .fit)
            .outlined(
              chosen: choice.id == chosen, context, corner: Metrics.Corner.control, line: .clear)
          if showing != .pictures { names(choice) }
        }
      }
    }

    private func button(_ choice: WindowChoice, @ViewBuilder label: () -> some View) -> some View {
      let picked = choice.id == chosen
      return Button {
        context.send(.choose(id, choice.id.rawValue))
      } label: {
        label()
      }
      .buttonStyle(Pressed())
      .accessibilityLabel(Reading.sentence([choice.name, choice.detail]))
      .accessibilityAddTraits(picked ? .isSelected : [])
    }
  }

  struct FriendTilesView: View {
    let tiles: [FriendTile]
    let context: Context

    private let shape = Metrics.Friend.width / Metrics.Friend.height

    var body: some View {
      if Fit.friendColumns(context.text) == 1 {
        VStack(spacing: 0) {
          ForEach(Array(tiles.enumerated()), id: \.element.id) { index, tile in
            if index > 0 { context.palette.rowLine.color.frame(height: Metrics.Row.line) }
            button(tile) {
              HStack(spacing: Metrics.Space.apart) {
                context.window(.friend(tile.window), false, [], []).frame(width: 104, height: 118)
                  .cutsAsSeen()
                names(tile)
                Spacer(minLength: 0)
              }
              .padding(.vertical, Metrics.Space.medium)
            }
          }
        }
      } else {
        LazyVGrid(
          columns: Array(
            repeating: GridItem(.flexible(), spacing: Metrics.Friend.between, alignment: .top),
            count: 2),
          spacing: Metrics.Friend.underEachRow
        ) {
          ForEach(tiles) { tile in
            button(tile) {
              VStack(alignment: .leading, spacing: Metrics.Gap.aThingAndItsWords) {
                context.window(.friend(tile.window), false, [], []).aspectRatio(
                  shape, contentMode: .fit
                )
                .cutsAsSeen()
                names(tile)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            }
          }
        }
      }
    }

    private func names(_ tile: FriendTile) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        Say(tile.name, .name)
        if let detail = tile.detail { Say(detail, .small) }
      }
      .multilineTextAlignment(.leading)
    }

    private func button(_ tile: FriendTile, @ViewBuilder label: () -> some View) -> some View {
      Button {
        context.send(.tap(tile.id.uuidString))
      } label: {
        label()
      }
      .buttonStyle(Pressed())
      .accessibilityLabel(Reading.sentence([tile.name, tile.detail]))
    }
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

    var body: some View {
      HStack(spacing: Metrics.Friend.between) {
        ForEach(Array(windows.enumerated()), id: \.offset) { _, window in
          context.window(.friend(window), false, [], [])
            .aspectRatio(Metrics.Friend.width / Metrics.Friend.height, contentMode: .fit)
            .frame(maxWidth: windows.count == 1 ? 200 : Metrics.Friend.width)
            .cutsAsSeen()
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
      .cutsAsSeen()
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
              .cutsAsSeen()
              .frame(maxHeight: .infinity)
          }
        }
      }
      .accessibilityHidden(true)
    }
  }
#endif
