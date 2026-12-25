#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  struct WindowChoicesView: View {
    let id: String
    let choices: [WindowChoice]
    let chosen: WindowID?
    let showing: WindowShowing
    let context: Context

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
            repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: columns),
          spacing: Metrics.Gap.twoCards
        ) {
          ForEach(choices) { tile($0) }
        }
      }
    }

    private func picture(_ window: WindowID) -> some View {
      let parts = context.now.calendar.dateComponents([.hour, .minute], from: context.now.now)
      let time = TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      return context.window(.window(window, at: time), false)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
          .overlay(outline(choice, otherwise: context.palette.cardLine.color))
      }
    }

    private func row(_ choice: WindowChoice) -> some View {
      button(choice) {
        let layout =
          context.text.isAccessibility
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
          : AnyLayout(HStackLayout(spacing: 16))
        layout {
          picture(choice.id).frame(width: 90, height: 120)
          names(choice)
          if let mark = Fit.mark(many: false, chosen: choice.id == chosen) {
            if !context.text.isAccessibility { Spacer(minLength: 0) }
            MarkView(mark: mark, context: context)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(outline(choice, otherwise: context.palette.cardLine.color))
      }
    }

    private func tile(_ choice: WindowChoice) -> some View {
      button(choice) {
        VStack(alignment: .leading, spacing: 8) {
          picture(choice.id)
            .aspectRatio(0.72, contentMode: .fit)
            .overlay(outline(choice, otherwise: .clear))
          if showing != .pictures { names(choice) }
        }
      }
    }

    private func outline(_ choice: WindowChoice, otherwise: Color) -> Outline {
      let picked = choice.id == chosen
      return Outline(
        color: picked ? context.palette.chosenLine.color : otherwise,
        width: picked ? Metrics.Card.chosenLine : Metrics.Card.line, corner: 12)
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
              HStack(spacing: 20) {
                context.window(.friend(tile.window), false).frame(width: 104, height: 118)
                names(tile)
                Spacer(minLength: 0)
              }
              .padding(.vertical, 16)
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
              VStack(alignment: .leading, spacing: 12) {
                context.window(.friend(tile.window), false).aspectRatio(shape, contentMode: .fit)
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

  struct FramedView: View {
    let windows: [FriendWindow]
    let context: Context

    var body: some View {
      HStack(spacing: Metrics.Friend.between) {
        ForEach(Array(windows.enumerated()), id: \.offset) { _, window in
          context.window(.friend(window), false)
            .aspectRatio(Metrics.Friend.width / Metrics.Friend.height, contentMode: .fit)
            .frame(maxWidth: windows.count == 1 ? 200 : Metrics.Friend.width)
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

    var body: some View {
      let parts = context.now.calendar.dateComponents([.hour, .minute], from: context.now.now)
      let time = TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      context.window(.window(id, at: time), moves)
        .frame(width: 168, height: 296)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .frame(maxWidth: .infinity)
    }
  }

  /// A widget, drawn as it will look.
  struct WidgetView: View {
    let message: Message
    let wide: Bool
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: 2) {
        Say(message.title, .heading)
        if let detail = message.detail { Say(detail, .small) }
        Spacer(minLength: 16)
        if !message.buttons.isEmpty {
          HStack(spacing: 8) {
            ForEach(Array(message.buttons.enumerated()), id: \.offset) { index, button in
              Say(button.label, .small)
                .foregroundStyle(index == 0 ? Colors.onMainButton.color : Colors.text.color)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                  if index == 0 {
                    RoundedRectangle(cornerRadius: 12).fill(Colors.mainButton.color)
                  } else {
                    Outline(color: Colors.text.opacity(0.33).color, corner: 12)
                  }
                }
            }
          }
        }
      }
      .foregroundStyle(Colors.text.color)
      .padding(Metrics.widgetMargin)
      .frame(width: wide ? nil : 158, alignment: .leading)
      .frame(maxWidth: wide ? .infinity : nil, minHeight: 158, alignment: .topLeading)
      // As tall as it is on the Home Screen, and never stretched to fill a short page.
      .fixedSize(horizontal: false, vertical: true)
      .background(context.window(nil, false).accessibilityHidden(true))
      .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      .accessibilityElement(children: .combine)
    }
  }
#endif
