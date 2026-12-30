#if canImport(SwiftUI)
  import Foundation
  import Look
  import Promises
  import SwiftUI
  import WidgetRules
  import WindowDrawing
  import WindowEngine

  /// One widget: the person's window, the card's words over it and its buttons on the dark below.
  /// The words say where they are, and the window keeps that place clear.
  public struct WidgetFace<Control: View>: View {
    private let card: WidgetCard
    private let facts: WindowFacts
    private let oneColor: Bool
    /// The wide and small ones are a button high: nothing stacks.
    private let compact: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    private let control: (WidgetCard.Button, ButtonFace) -> Control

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
      VStack(alignment: .leading, spacing: Metrics.Space.tight) {
        // The words are given their room first, so a button never makes a time smaller.
        fitted.anchorPreference(key: Places.self, value: .bounds) { Places.Found(words: [$0]) }
          .layoutPriority(1)
        Spacer(minLength: 0)
        if !card.buttons.isEmpty { buttons }
      }
      .padding(Metrics.widgetMargin)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .backgroundPreferenceValue(Places.self) { found in
        GeometryReader { space in
          WindowView(
            facts, style: oneColor ? .oneColor : .widget,
            words: found.words.map { space[$0] }, buttons: found.buttons.map { space[$0] },
            runs: false)
        }
      }
    }

    private var ink: Color { card.dimmed ? Colors.awakeText.color : Colors.text.color }

    /// A widget can't scroll or grow, so the words are as large as fits whole, up to the person's own
    /// size. VoiceOver has them all.
    private var fitted: some View {
      ViewThatFits(in: .vertical) {
        words.dynamicTypeSize(...DynamicTypeSize.accessibility2)
        words.dynamicTypeSize(...DynamicTypeSize.xxLarge)
        words.dynamicTypeSize(...DynamicTypeSize.large)
      }
    }

    /// A time never breaks before its "am" or "pm".
    private func whole(_ sentence: String) -> String {
      sentence.replacingOccurrences(
        of: "(?<=[0-9]) (?=[ap]m)", with: "\u{00A0}", options: .regularExpression)
    }

    private var words: some View {
      VStack(alignment: .leading, spacing: 0) {
        if let lead = card.lead {
          // The padlock is part of the line, so a second line has the whole width.
          (card.padlock
            ? Text("\(Image(systemName: "lock.fill")) \(whole(lead))") : Text(whole(lead)))
            .typeStyle(card.big != nil ? .lead : compact ? .heading : .title)
            .imageScale(.small)
            // Over a time in a low one it stays one line, and gets smaller to fit. At the largest
            // sizes it takes two, so that none of it is cut off.
            .lineLimit(card.big == nil ? 3 : compact && !typeSize.isAccessibilitySize ? 1 : 2)
            .fixedSize(horizontal: false, vertical: true)
        }
        // A time never breaks over two lines.
        if let big = card.big { Text(big).typeStyle(.title).lineLimit(1) }
        // In the low ones two buttons leave no room for a second sentence. VoiceOver has it.
        if let note = card.note, !(compact && !card.buttons.isEmpty && card.big == nil) {
          Text(note).typeStyle(.lead)
        }
      }
      .foregroundStyle(ink)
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

    private var buttons: some View {
      row.anchorPreference(key: Places.self, value: .bounds) { Places.Found(buttons: [$0]) }
    }

    @ViewBuilder private var each: some View {
      let alone = card.buttons.count == 1
      ForEach(Array(card.buttons.enumerated()), id: \.offset) { _, button in
        control(
          button,
          ButtonFace(
            label: button.label, main: button.filled, dimmed: card.dimmed,
            narrow: !alone, alone: alone)
        )
        // One by itself is as wide as its words.
        .fixedSize(horizontal: alone, vertical: false)
      }
    }
  }

  /// The look of a button: the main one filled, a second one outlined.
  public struct ButtonFace: View {
    let label: String
    let main: Bool
    let dimmed: Bool
    var narrow = false
    var alone = false

    public var body: some View {
      let fill = dimmed ? Colors.awakeText.color : Colors.mainButton.color
      let shape = RoundedRectangle(cornerRadius: Metrics.Corner.button)
      Text(label)
        .typeStyle(.button)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(main ? Colors.onMainButton.color : fill)
        .padding(
          .horizontal,
          narrow ? Metrics.Space.close : alone ? Metrics.Space.clear : Metrics.Space.medium
        )
        .frame(maxWidth: .infinity, minHeight: Metrics.tap)
        .background(main ? AnyShapeStyle(fill) : AnyShapeStyle(.clear), in: shape)
        .overlay {
          if !main { shape.strokeBorder(fill.opacity(Colors.secondButtonLineAlpha)) }
        }
    }
  }

  private struct Places: PreferenceKey {
    struct Found {
      var words: [Anchor<CGRect>] = []
      var buttons: [Anchor<CGRect>] = []
    }
    static var defaultValue: Found { Found() }
    static func reduce(value: inout Found, nextValue: () -> Found) {
      let next = nextValue()
      value.words += next.words
      value.buttons += next.buttons
    }
  }
#endif
