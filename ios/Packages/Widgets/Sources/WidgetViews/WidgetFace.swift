#if canImport(SwiftUI)
  import Foundation
  import Look
  import Promises
  import SwiftUI
  import WidgetRules
  import WindowDrawing
  import WindowEngine

  /// One widget: the person's window, the card's words over its sky and its buttons on the land.
  /// The words say where they are, and the window keeps that place clear.
  public struct WidgetFace<Control: View>: View {
    private let card: WidgetCard
    private let facts: WindowFacts
    private let oneColor: Bool
    /// The wide and small ones are a button high: nothing stacks.
    private let compact: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    private let control: (WidgetCard.Button, ButtonFace) -> Control

    /// From the top left to the letters.
    private static var edge: Double { SmallSky.edge }
    private static var leastRoom: Double { SmallSky.leastRoom }

    /// `control` makes each face something that can be pressed.
    public init(
      _ card: WidgetCard, _ facts: WindowFacts, oneColor: Bool = false, compact: Bool = false,
      @ViewBuilder control: @escaping (WidgetCard.Button, ButtonFace) -> Control
    ) {
      self.card = card
      self.facts = facts
      self.oneColor = oneColor
      self.compact = compact
      self.control = control
    }

    public var body: some View {
      GeometryReader { space in
        face(wordsRoom(space.size))
      }
    }

    private func face(_ room: CGFloat?) -> some View {
      VStack(alignment: .leading, spacing: Metrics.Space.tight) {
        // The words are given their room first, so a button never makes a time smaller. They're
        // only measured here: their color follows the sky behind them, which is drawn below.
        fitted(Colors.text.color)
          .hidden()
          .anchorPreference(key: Places.self, value: .bounds) { [$0] }
          .frame(maxWidth: room, alignment: .leading)
          .layoutPriority(1)
        Spacer(minLength: 0)
        // The button lies on the view, which is drawn as it is without one.
        if !card.buttons.isEmpty { row }
      }
      .padding(.horizontal, Self.edge)
      .padding(.top, Self.edge - firstLine.empty)
      .padding(.bottom, Metrics.widgetMargin)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .backgroundPreferenceValue(Places.self) { found in
        GeometryReader { space in
          scene(words: found.map { space[$0] }, size: space.size, room: room)
        }
      }
    }

    /// How wide the words may be, so that they stay left of the moon, and in a low widget of the
    /// light too: words would push the light down, and it would no longer say what Tonight's does.
    /// Nil where neither is in the way, or there's too little room beside it to read in.
    private func wordsRoom(_ size: CGSize) -> CGFloat? {
      // A sentence in the small one needs all its width, or it gets too small to read.
      guard card.big != nil || !isSmall(size) else { return nil }
      let sky = WindowEngine().draw(facts, placement(size))
      let left = sky.below.filter { $0.role == .moon || compact && $0.role == .light }
        .map(\.outline.bounds.x).min()
      let room = left.flatMap { left -> Double? in
        if isSmall(size) { return SmallSky.room(lightLeft: left) }
        let room = left - Self.edge - 5
        return room >= Self.leastRoom ? room : nil
      }
      return room.map { CGFloat($0) }
    }

    private func isSmall(_ size: CGSize) -> Bool {
      compact && size.width < Self.leastRoom * 2
    }

    /// The view as it is for this size. In the small one the light stands as far from the right
    /// edge as the words do from the left, so that it's clear of them.
    private func placement(_ size: CGSize, words: [CGRect] = []) -> Placement {
      // The window keeps 5 points between words and a light below them. The small one needs more.
      let below = isSmall(size) ? SmallSky.clearOfLight - 5 : 0
      return Placement(
        width: size.width, height: size.height, style: oneColor ? .oneColor : .widget,
        words: words.map {
          Box(x: $0.minX, y: $0.minY, width: $0.width, height: $0.height + below)
        },
        lightMargin: isSmall(size) ? Self.edge : nil)
    }

    /// The window, and over it the words in the color that reads on its sky there.
    private func scene(words: [CGRect], size: CGSize, room: CGFloat?) -> some View {
      let placement = placement(size, words: words)
      return ZStack(alignment: .topLeading) {
        WindowView(facts, placement, runs: false)
        if let place = words.first {
          fitted(ink(WindowEngine().draw(facts, placement).ink))
            // As wide as they were offered when measured, so they break as they did.
            .frame(
              width: max(0, min(size.width - 2 * Self.edge, room ?? .infinity)),
              height: place.height,
              alignment: .topLeading
            )
            .offset(x: place.minX, y: place.minY)
        }
      }
    }

    private func ink(_ sky: Ink) -> Color {
      if card.dimmed { return Colors.awakeText.color }
      // iPhone gives a tinted Home Screen its own color.
      if oneColor { return Colors.text.color }
      return switch sky {
      case .light: Colors.text.color
      case .dark: Colors.textOnDaySky.color
      case .locked: Hour.locked.text.color
      }
    }

    private var leadStyle: TypeStyle {
      card.big != nil ? .smallHeading : compact ? .heading : .title
    }

    private var firstLine: TypeStyle { card.lead != nil ? leadStyle : .title }

    /// A widget can't scroll or grow, so the words are as large as fits whole, up to the person's own
    /// size. VoiceOver has them all.
    private func fitted(_ ink: Color) -> some View {
      ViewThatFits(in: .vertical) {
        words.dynamicTypeSize(...DynamicTypeSize.accessibility2)
        words.dynamicTypeSize(...DynamicTypeSize.xxLarge)
        words.dynamicTypeSize(...DynamicTypeSize.large)
      }
      .foregroundStyle(ink)
    }

    /// A time never breaks before its "am" or "pm".
    private func whole(_ sentence: String) -> String {
      sentence.replacingOccurrences(
        of: "(?<=[0-9]) (?=[ap]m)", with: "\u{00A0}", options: .regularExpression)
    }

    private var words: some View {
      VStack(alignment: .leading, spacing: 0) {
        if let lead = card.lead {
          Text(whole(lead))
            .typeStyle(leadStyle)
            // Over a time in a low one it stays one line, and gets smaller to fit. At the largest
            // sizes it takes two, so that none of it is cut off.
            .lineLimit(card.big == nil ? 3 : compact && !typeSize.isAccessibilitySize ? 1 : 2)
            .fixedSize(horizontal: false, vertical: true)
        }
        // A time never breaks over two lines.
        if let big = card.big {
          BigTime(big, .title)
            .padding(
              .top,
              card.lead == nil
                ? 0 : Gap.blocks.between(TypeStyle.smallHeading.empty, TypeStyle.title.empty))
        }
        // In the low ones two buttons leave no room for a second sentence. VoiceOver has it.
        if let note = card.note, !(compact && !card.buttons.isEmpty && card.big == nil) {
          let style: TypeStyle = compact ? .small : .lead
          let above = card.big != nil ? TypeStyle.title : leadStyle
          Text(note).typeStyle(style)
            // The large one has the height, and iOS 26 would still draw it at half its size.
            .fixedSize(horizontal: false, vertical: !compact)
            .padding(.top, max(0, Gap.words.between(above.empty, style.empty)))
        }
      }
      .minimumScaleFactor(0.5)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(card.voice)
      .privacySensitive(card.isPrivate)
    }

    @ViewBuilder private var row: some View {
      if compact {
        HStack(spacing: Metrics.Space.close) { each }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: Metrics.Space.near) { each }
          VStack(spacing: Metrics.Space.close) { each }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
      }
    }

    @ViewBuilder private var each: some View {
      let alone = card.buttons.count == 1
      let night = facts.span?.contains(facts.now) == true
      ForEach(Array(card.buttons.enumerated()), id: \.offset) { _, button in
        control(
          button,
          ButtonFace(
            label: button.label, main: button.filled, dimmed: card.dimmed, night: night,
            narrow: !alone, alone: alone, oneColor: oneColor)
        )
        // One by itself is as wide as its words.
        .fixedSize(horizontal: alone, vertical: false)
      }
    }
  }

  /// The look of a button: the one that goes on is filled, any other is a quiet block.
  public struct ButtonFace: View {
    let label: String
    let main: Bool
    let dimmed: Bool
    /// From the lock to the unlock nothing is white.
    var night = false
    var narrow = false
    var alone = false
    var oneColor = false

    public var body: some View {
      let hour = night ? Hour.locked : .evening
      let shape = RoundedRectangle(cornerRadius: Metrics.Corner.button)
      let fill = dimmed ? Colors.awakeText.color : hour.mainButton.color
      let quietWords = dimmed ? Colors.awakeText.color : hour.text.color
      Text(label)
        .typeStyle(.button)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(main ? hour.onMainButton.color : quietWords)
        .padding(
          .horizontal,
          narrow ? Metrics.Space.close : alone ? Metrics.Space.clear : Metrics.Space.medium
        )
        .frame(maxWidth: .infinity, minHeight: Metrics.tap)
        .background(main ? fill : hour.block.color, in: shape)
        // A quiet block lets the view through, houses and all, so it has its own ground. Where
        // iPhone tints everything, a solid one would swallow its words.
        .background(main || oneColor ? .clear : hour.ground.color, in: shape)
    }
  }

  private struct Places: PreferenceKey {
    static var defaultValue: [Anchor<CGRect>] { [] }
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
      value += nextValue()
    }
  }
#endif
