#if canImport(SwiftUI)
  import Look
  import Promises
  import SwiftUI
  import WidgetRules
  import WindowDrawing

  /// What the windows hang on.
  public struct FriendsGround: View {
    public init() {}
    public var body: some View {
      LinearGradient(
        colors: [Hour.evening.sky.color, Hour.evening.ground.color], startPoint: .top,
        endPoint: .center)
    }
  }

  /// The Friends widget: their windows with their names, whoever says go to bed, or an empty one to
  /// hang a friend's window in. `columns` is nil for the small one, which is one window's view.
  public struct FriendsFace<Control: View>: View {
    private let card: FriendsCard
    private let columns: Int?
    private let at: Date
    private let sky: SkyPlace
    private let control: (ButtonFace) -> Control

    public init(
      _ card: FriendsCard, columns: Int?, at: Date, sky: SkyPlace,
      @ViewBuilder control: @escaping (ButtonFace) -> Control
    ) {
      self.card = card
      self.columns = columns
      self.at = at
      self.sky = sky
      self.control = control
    }

    public var body: some View {
      Group {
        if let asked = card.goToBed {
          beside(asked.friend.window) { asking(asked) }
        } else if let empty = card.empty {
          beside(Self.nobody) {
            Text(empty).typeStyle(columns == nil ? .body : .heading).minimumScaleFactor(0.5)
          }
        } else if let columns {
          grid(columns)
        } else if let one = card.tiles.first {
          alone(one)
        }
      }
      .foregroundStyle(Colors.text.color)
      // A widget can't scroll or grow. VoiceOver has all the words.
      .dynamicTypeSize(...DynamicTypeSize.xxLarge)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The window shown where there's no friend's yet.
    private static var nobody: FriendWindow {
      FriendWindow(
        look: WindowLook(window: .rooftops, shape: .panes, frame: .white), hour: .evening,
        lightIsOn: true)
    }

    /// Width over height of a window that isn't round.
    private static var shape: Double { 0.92 }
    /// How far across the small one its words may go.
    private static var leftOfLight: Double { 0.71 }
    /// From one window to the one beside it.
    private static var between: Double { 14 }

    private func window(_ window: FriendWindow) -> some View {
      FriendWindowView(window, now: at, sky: sky)
        .aspectRatio(window.look.shape == .round ? 1 : Self.shape, contentMode: .fit)
    }

    private func alone(_ tile: FriendsCard.Tile) -> some View {
      GeometryReader { space in
        ZStack(alignment: .topLeading) {
          FriendWindowView(tile.window, now: at, sky: sky, bare: true)
          VStack(alignment: .leading, spacing: 0) {
            Text(tile.name).typeStyle(.heading)
            Text(tile.there).typeStyle(.small)
          }
          .lineLimit(1)
          .minimumScaleFactor(0.6)
          // A day sky is bright.
          .foregroundStyle(
            tile.window.hour == .day ? Colors.textOnDaySky.color : Colors.text.color
          )
          // Left of their light, which the window hangs there whatever the words are.
          .frame(
            width: space.size.width * Self.leftOfLight - Metrics.widgetMargin, alignment: .leading
          )
          .padding(Metrics.widgetMargin)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(card.voice)
    }

    private func grid(_ columns: Int) -> some View {
      let rows = stride(from: 0, to: card.tiles.count, by: columns).map {
        Array(card.tiles[$0..<min($0 + columns, card.tiles.count)])
      }
      return VStack(spacing: Metrics.Space.medium) {
        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
          HStack(alignment: .top, spacing: Self.between) {
            ForEach(row) { tile in
              VStack(spacing: Metrics.Space.close) {
                // A round one is shorter than the others, and hangs level with them.
                Color.clear.aspectRatio(Self.shape, contentMode: .fit)
                  .overlay { window(tile.window) }
                Text(tile.name).typeStyle(.smallHeading).lineLimit(1).minimumScaleFactor(0.6)
              }
              .frame(maxWidth: .infinity)
              .accessibilityElement(children: .ignore)
              .accessibilityLabel("\(tile.name). \(tile.there).")
            }
            // A short row keeps its windows the size of the others.
            ForEach(row.count..<columns, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
          }
        }
      }
      .padding(Metrics.widgetMargin)
    }

    private func beside(_ one: FriendWindow, @ViewBuilder _ words: () -> some View) -> some View {
      HStack(spacing: Metrics.Space.apart) {
        if columns != nil { window(one).frame(maxWidth: 112) }
        words().frame(maxWidth: .infinity, alignment: .leading)
      }
      .padding(Metrics.Space.apart)
    }

    private func asking(_ asked: FriendsCard.GoToBed) -> some View {
      VStack(alignment: .leading, spacing: Metrics.Space.hair) {
        VStack(alignment: .leading, spacing: Metrics.Space.hair) {
          Text(asked.says).typeStyle(.name)
          Text(asked.line).typeStyle(.title)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        // The words keep their size, and the room between them and the button gives way.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        if let button = asked.button {
          Spacer(minLength: Metrics.Space.tight)
          control(ButtonFace(label: button, main: true, dimmed: false))
        }
      }
      .frame(maxHeight: 130)
    }
  }
#endif
