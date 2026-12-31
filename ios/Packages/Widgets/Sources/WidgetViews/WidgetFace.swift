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
    /// The least room beside the moon for words in the wider ones.
    private static var leastRoom: Double { 90 }
    /// Under this a widget with a button's height is the small one.
    private static var widestSmall: Double { 180 }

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

    /// How much of the width the words may have, where something stands beside them.
    private struct Room {
      /// Everything but the small line over a time in the small one, which lies above the light
      /// and has the whole width.
      var words: CGFloat?
      var beside: CGFloat?
      var small = false
    }

    public var body: some View {
      GeometryReader { space in
        let room = wordsRoom(space.size)
        let small = isSmall(space.size)
        face(
          small && card.big != nil
            ? Room(beside: room, small: small) : Room(words: room, small: small))
      }
    }

    private func face(_ room: Room) -> some View {
      VStack(alignment: .leading, spacing: Metrics.Space.tight) {
        // The words are given their room first, so a button never makes a time smaller. They're
        // only measured here: their color follows the sky behind them, which is drawn below.
        fitted(Colors.text.color, beside: room.beside, small: room.small)
          .hidden()
          .frame(maxWidth: room.words, alignment: .leading)
          .layoutPriority(1)
        Spacer(minLength: 0)
        // The button lies on the view, which is drawn as it is without one.
        if !card.buttons.isEmpty { row }
      }
      .padding(.horizontal, Self.edge)
      .padding(.top, Self.edge - firstLine.empty)
      // With no button the words may run near the foot of a small one.
      .padding(.bottom, card.buttons.isEmpty ? Metrics.Space.close : Metrics.widgetMargin)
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
        if compact, let big = card.big {
          return SmallSky.room(lightLeft: left, time: SmallSky.width(of: big))
        }
        let room = left - Self.edge - 5
        return room >= Self.leastRoom ? room : nil
      }
      return room.map { CGFloat($0) }
    }

    private func isSmall(_ size: CGSize) -> Bool {
      compact && size.width < Self.widestSmall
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
    private func scene(words: [CGRect], size: CGSize, room: Room) -> some View {
      let placement = placement(size, words: words)
      return ZStack(alignment: .topLeading) {
        WindowView(facts, placement, runs: false)
        if let first = words.first {
          let place = words.reduce(first) { $0.union($1) }
          fitted(
            ink(WindowEngine().draw(facts, placement).ink), beside: room.beside, small: room.small
          )
          // As wide as they were offered when measured, so they break as they did.
          .frame(
            width: max(0, min(size.width - 2 * Self.edge, room.words ?? .infinity)),
            height: place.height,
            alignment: .topLeading
          )
          .offset(x: place.minX, y: place.minY)
        }
      }
    }

    private func ink(_ sky: Ink) -> Color {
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
    private func fitted(_ ink: Color, beside: CGFloat?, small: Bool) -> some View {
      // In the small one a day's name at the largest sizes would break inside itself.
      let largest = small ? DynamicTypeSize.xxLarge : .accessibility2
      return ViewThatFits(in: .vertical) {
        words(beside).dynamicTypeSize(...largest)
        words(beside).dynamicTypeSize(...DynamicTypeSize.xxLarge)
        words(beside).dynamicTypeSize(...DynamicTypeSize.large)
      }
      .foregroundStyle(ink)
    }

    /// A time never breaks before its "am" or "pm".
    private func whole(_ sentence: String) -> String {
      sentence.replacingOccurrences(
        of: "(?<=[0-9]) (?=[ap]m)", with: "\u{00A0}", options: .regularExpression)
    }

    /// Each line says where it is, so that the window keeps clear of it and no more.
    private func words(_ beside: CGFloat?) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        if let lead = card.lead {
          Text(whole(lead))
            .typeStyle(leadStyle)
            // No limit of lines: cut short, a larger size would seem to fit and lose words.
            .fixedSize(horizontal: false, vertical: true)
            .anchorPreference(key: Places.self, value: .bounds) { [$0] }
        }
        // A time never breaks over two lines.
        if let big = card.big {
          // At a large size of text it may be too wide beside the light. Then it's set at the
          // usual size, at which the room was measured.
          ViewThatFits(in: .horizontal) {
            BigTime(big, .title)
            BigTime(big, .title).dynamicTypeSize(...DynamicTypeSize.large)
          }
          .anchorPreference(key: Places.self, value: .bounds) { [$0] }
          .frame(maxWidth: beside, alignment: .leading)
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
            // Left to the height, iPhone draws it at a fraction with room to spare.
            .fixedSize(horizontal: false, vertical: true)
            .anchorPreference(key: Places.self, value: .bounds) { [$0] }
            .frame(maxWidth: beside, alignment: .leading)
            .padding(.top, max(0, Gap.words.between(above.empty, style.empty)))
        }
      }
      .minimumScaleFactor(SmallSky.leastScale)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(card.voice)
      .privacySensitive(card.isPrivate)
    }

    @ViewBuilder private var row: some View {
      if compact {
        ViewThatFits(in: .horizontal) {
          ByWords(spacing: Metrics.Space.close) { each }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
          ByWords(spacing: Metrics.Space.close) { each }.dynamicTypeSize(...DynamicTypeSize.large)
        }
      } else {
        // At the large sizes of text they stand one over the other.
        Group {
          if typeSize > .xxLarge {
            VStack(spacing: Metrics.Space.close) { each }
          } else {
            ByWords(spacing: Metrics.Space.near) { each }
          }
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
            label: button.label, main: button.filled, night: night, alone: alone,
            oneColor: oneColor)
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
    /// From the lock to the unlock nothing is white.
    var night = false
    var alone = false
    var oneColor = false

    public var body: some View {
      let hour = night ? Hour.locked : .evening
      let shape = RoundedRectangle(cornerRadius: Metrics.Corner.button)
      // The quiet block as a day's page has it, solid: it stands out on the dark land of the
      // night and on the pale land of the morning alike.
      let quiet = Hour.day.block.over(Hour.day.ground)
      Text(label)
        .typeStyle(.button)
        .lineLimit(1)
        .minimumScaleFactor(SmallSky.leastScale)
        .foregroundStyle(main ? hour.onMainButton.color : hour.text.color)
        .padding(.horizontal, alone ? Metrics.Space.clear : Metrics.Space.medium)
        .frame(maxWidth: .infinity, minHeight: Metrics.tap)
        // Where iPhone tints everything, a solid block would swallow its words.
        .background(
          main ? hour.mainButton.color : oneColor ? hour.block.color : quiet.color, in: shape)
    }
  }

  /// Buttons side by side, as tall as each other, that share the width by their words.
  private struct ByWords: Layout {
    let spacing: Double

    private func widths(_ width: Double?, _ buttons: Subviews) -> [Double] {
      let wanted = buttons.map { Double($0.sizeThatFits(.unspecified).width) }
      let all = wanted.reduce(0, +)
      guard let width, all > 0 else { return wanted }
      let room = max(0, width - spacing * Double(buttons.count - 1))
      // With room to spare each gets as much more; with too little, each gives by its length.
      return wanted.map { room >= all ? $0 + (room - all) / Double(wanted.count) : $0 * room / all }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
      let widths = widths(proposal.width.map(Double.init), subviews)
      let heights = zip(subviews, widths).map {
        $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height
      }
      return CGSize(
        width: widths.reduce(0, +) + spacing * Double(max(0, subviews.count - 1)),
        height: heights.max() ?? 0)
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
    ) {
      var x = bounds.minX
      for (button, width) in zip(subviews, widths(bounds.width, subviews)) {
        button.place(
          at: CGPoint(x: x, y: bounds.minY),
          proposal: ProposedViewSize(width: width, height: bounds.height))
        x += width + spacing
      }
    }
  }

  private struct Places: PreferenceKey {
    static var defaultValue: [Anchor<CGRect>] { [] }
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
      value += nextValue()
    }
  }
#endif
