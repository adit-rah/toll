#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// What every part needs to draw itself.
  @MainActor struct Context {
    let light: LightLevel
    /// The colors of its hour, on its ground.
    let palette: Palette
    let layout: Page.Layout
    let text: TextSize
    /// Between the margins.
    let width: CGFloat
    /// The whole screen, from edge to edge.
    let screen: Double
    let now: Snapshot
    /// Whether a time can be changed on this page. A note about it keeps the room of its longest.
    let stepsTimes: Bool
    /// Whether what moves may slide. Otherwise it fades.
    let slides: Bool
    let send: (PageInput) -> Void
    /// Notes what was measured, so what depends on it moves with what the page is doing.
    let follow: (() -> Void) -> Void
    /// How far the page was scrolled when they left it, and that it has been now: someone is reading.
    let scrolledTo: Double
    let scrolled: (Double) -> Void
    /// Goes up when a tap makes a page into another one under the same name.
    let turnedOver: Int
    /// A finger on the handle of drag to lock: how far it has come, and whether it has let go.
    let pull: (CGSize, Bool) -> Void
    /// The window, for the parts that show one.
    /// The rectangles are where words stand on it, in its own points.
    let window: (Page.Picture?, Bool, _ words: [CGRect], _ buttons: [CGRect]) -> AnyView
    /// What it says, as a widget on the person's window.
    let widget: (Message) -> AnyView

    var ink: Color { palette.text.color }
    /// For what's read after a name.
    var secondInk: Color { palette.secondText.color }
    var night: Bool { light.isNight }
    /// How a control turns under the finger that's on it.
    var turns: Animation? { slides ? .turns : nil }
    /// The color behind the page, for what has to be cut out of a filled shape.
    var behind: Color { palette.ground.color }
  }

  /// Words from a page, in one of the type styles, never cut off.
  struct Say: View {
    let phrase: Phrase
    let style: TypeStyle
    var tabular = false

    init(_ phrase: Phrase, _ style: TypeStyle, tabular: Bool = false) {
      self.phrase = phrase
      self.style = style
      self.tabular = tabular
    }

    @Environment(\.dynamicTypeSize) private var size

    /// Left to itself, iPhone turns the old letters into the new ones, which can't be read on the way, and
    /// a sentence that takes another line lies over itself. So a sentence changes at once, wherever it's
    /// carried, and only a time or a number fades. In a group of its own the new words stand where the old
    /// ones are, also while the page around them moves.
    var body: some View {
      whole.contentTransition(tabular ? .opacity : .identity).geometryGroup()
    }

    @ViewBuilder private var whole: some View {
      let drawn = WholeWords.drawn(phrase, TextSize(size))
      if WholeWords.mayNotFit(drawn, TextSize(size)) {
        WholeText(words: drawn, style: style, tabular: tabular, size: size)
          .modifier(WordsMeasured(style: style))
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(phrase.voice)
          .accessibilityAddTraits(.isStaticText)
      } else {
        text(WholeWords.held(drawn)).accessibilityLabel(phrase.voice)
      }
    }

    private func text(_ words: String) -> some View {
      Text(words)
        .typeStyle(style, tabular: tabular)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(WordsMeasured(style: style))
    }
  }

  /// Nothing to see, as tall as the note is with its longest times. Tapping never changes it, so what's
  /// under the note stays where it is.
  struct RoomOfLongest: View {
    let words: Phrase
    let context: Context

    var body: some View {
      Say(Phrase(WholeWords.atLongest(WholeWords.drawn(words, context.text))), .small)
        .transformPreference(WordsAt.self) { $0 = [] }
        .hidden()
    }
  }

  /// A press shows at once and fades out, and nothing moves. Only the fade is animated: a label that
  /// takes a new place in the same moment mustn't be carried there by it.
  struct Pressed: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
      let isPressed = configuration.isPressed
      configuration.label
        .animation(isPressed ? nil : .easeOut(duration: StageNumbers.pressedGoes)) {
          $0.opacity(isPressed ? StageNumbers.pressed : 1)
        }
        .contentShape(Rectangle())
    }
  }

  struct Outline: View {
    let color: Color
    var width = Metrics.Card.line
    var corner = Metrics.Corner.card

    var body: some View {
      RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(
        color, lineWidth: width)
    }
  }

  /// Both name the same sizes in the same order.
  extension TextSize {
    init(_ size: DynamicTypeSize) {
      self = zip(DynamicTypeSize.allCases, Self.allCases).first { $0.0 == size }?.1 ?? .large
    }
  }

  extension DynamicTypeSize {
    init(_ size: TextSize) {
      self = Self.allCases.first { TextSize($0) == size } ?? .large
    }
  }
#endif
