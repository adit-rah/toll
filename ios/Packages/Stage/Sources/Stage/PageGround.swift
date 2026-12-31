#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// The window's color of land under a list that comes up into the picture, over the whole width
  /// and to the bottom of the phone.
  struct ListGround: View {
    let color: Color
    let listTop: Double

    var body: some View {
      VStack(spacing: 0) {
        Color.clear.frame(height: max(0, listTop - StageNumbers.groundFade))
        LinearGradient(colors: [color.opacity(0), color], startPoint: .top, endPoint: .bottom)
          .frame(height: StageNumbers.groundFade)
        color
      }
      .accessibilityHidden(true)
    }
  }

  @MainActor enum NearLand {
    static func color(_ light: LightLevel) -> Color {
      switch light {
      case .day: Colors.textOnDaySky.color
      case .locked: Colors.lockedPage.color
      case .awake: Colors.awakePage.color
      case .paper: Colors.paperPage.color
      case .evening, .lists: Colors.listPage.color
      }
    }
  }

  /// The empty sky around the light, the one place a drag down starts. The button on the page does the
  /// same, so VoiceOver passes it by.
  struct DragHandle: View {
    let screen: Double
    let pull: (CGSize, Bool) -> Void
    @GestureState private var isPulled = false

    var body: some View {
      Color.clear
        .frame(width: screen / 2)
        .frame(minHeight: Metrics.Gap.wordsToWhatTheyIntroduce, maxHeight: .infinity)
        .contentShape(Rectangle())
        .keepsDrags()
        .gesture(
          DragGesture(minimumDistance: 16)
            .updating($isPulled) { _, isPulled, _ in isPulled = true }
            .onChanged { pull($0.translation, false) }
            .onEnded { pull($0.translation, true) }
        )
        // Where iPhone takes the finger away nothing has ended, and the light goes back.
        .onChange(of: isPulled) { if !isPulled { pull(.zero, true) } }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .accessibilityHidden(true)
    }
  }

  /// Whether a field on the page has the keyboard.
  struct Writing: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
  }

  /// Scrolls only when it has to, and then its last line fades so people see there's more.
  struct Scrolling<Content: View>: View {
    let turnedOver: Int
    @Environment(\.dynamicTypeSize) private var size
    /// How far it was when they left it.
    let from: Double
    let scrolled: (Double) -> Void
    @ViewBuilder let content: Content
    @State private var more = false
    @State private var atTop = true
    @State private var words: [Cut.Words] = []
    @State private var things: [Cut.Span] = []
    /// What grows at the end stays in sight, such as the line being written.
    private let keepsEnd: Bool
    /// Before that the page shows its question.
    @State private var writing = false
    @State private var position: ScrollPosition

    init(
      turnedOver: Int, from: Double, keepsEnd: Bool, scrolled: @escaping (Double) -> Void,
      @ViewBuilder content: () -> Content
    ) {
      (self.turnedOver, self.from, self.scrolled) = (turnedOver, from, scrolled)
      self.content = content()
      self.keepsEnd = keepsEnd
      _position = State(initialValue: from > 0 ? ScrollPosition(y: from) : ScrollPosition())
    }

    var body: some View {
      GeometryReader { space in
        ScrollView {
          content.frame(minHeight: space.size.height, alignment: .top)
            .coordinateSpace(.named(WordsAt.space))
            .pressesAtOnce()
        }
        .onPreferenceChange(WordsAt.self) { [words = $words] in words.wrappedValue = $0 }
        .onPreferenceChange(ThingsAt.self) { [things = $things] in things.wrappedValue = $0 }
        .onPreferenceChange(Writing.self) { [writing = $writing] in writing.wrappedValue = $0 }
        .scrollPosition($position)
        // Said outright: iPhone's own anchor only holds an end that was in sight, and the keyboard hides it.
        .onScrollGeometryChange(for: Double.self) { geometry in
          geometry.contentSize.height - geometry.containerSize.height
        } action: { _, _ in
          if keepsEnd, writing { position.scrollTo(edge: .bottom) }
        }
        .onChange(of: turnedOver) { position.scrollTo(edge: .top) }
        .scrollBounceBehavior(.basedOnSize)
        .onScrollPhaseChange { _, _, now in
          scrolled(now.geometry.contentOffset.y + now.geometry.contentInsets.top)
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
          // Whatever the edge cuts is under the fade, a button too: a hard edge through one looks broken.
          Fit.fades(below: geometry.contentSize.height - geometry.visibleRect.maxY)
        } action: { _, below in
          more = below
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
          geometry.contentOffset.y + geometry.contentInsets.top < 1
        } action: { _, top in
          atTop = top
        }
        .mask {
          // Once they've scrolled they know there's more, and an edge that moved would jump.
          let edge = space.size.height
          let large = size.isAccessibilitySize
          let lift =
            more && atTop ? Cut.lift(edge: edge, words: words, things: things, large: large) : 0
          VStack(spacing: 0) {
            Color.black
            LinearGradient(
              colors: [.black, .black.opacity(more ? StageNumbers.fadeLeaves : 1)],
              startPoint: .top, endPoint: .bottom
            )
            .frame(height: StageNumbers.scrollFade)
            Color.clear.frame(height: lift)
          }
        }
      }
    }
  }
#endif
