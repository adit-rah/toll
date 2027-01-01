#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// The hour's air at the top of a page for reading, going over into its ground.
  struct Air: View {
    let color: Color
    let ground: Color

    var body: some View {
      LinearGradient(colors: [color, ground], startPoint: .top, endPoint: .bottom)
        .opacity(Metrics.View.airShows)
        .frame(height: Metrics.View.air)
        .accessibilityHidden(true)
    }
  }

  /// Whether a field on the page has the keyboard.
  struct Writing: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
  }

  /// What scrolls, only when it has to, down to the bottom of the screen, and the foot that stays put
  /// over the end of it. What goes under the foot goes into the page's ground, so people see there's
  /// more.
  struct Scrolling<Content: View, Foot: View>: View {
    let turnedOver: Int
    let ground: Color
    let scrolled: (Double) -> Void
    @Binding var sight: InSight
    /// Given how tall it has to be at least.
    let content: (Double) -> Content
    let foot: Foot
    /// Until it's measured there's more: what goes under the foot is never seen through it.
    @State private var more = true
    @State private var atTop = true
    /// What grows at the end stays in sight, such as the line being written.
    private let keepsEnd: Bool
    /// Before that the page shows its question.
    @State private var writing = false
    @State private var position: ScrollPosition

    /// `from` is how far it was when they left it.
    init(
      turnedOver: Int, from: Double, keepsEnd: Bool, ground: Color,
      scrolled: @escaping (Double) -> Void, sight: Binding<InSight>,
      @ViewBuilder content: @escaping (Double) -> Content, @ViewBuilder foot: () -> Foot
    ) {
      (self.turnedOver, self.ground, self.scrolled) = (turnedOver, ground, scrolled)
      (self.content, self.foot, self.keepsEnd) = (content, foot(), keepsEnd)
      _sight = sight
      _position = State(initialValue: from > 0 ? ScrollPosition(y: from) : ScrollPosition())
    }

    var body: some View {
      GeometryReader { room in
        let tall = room.size.height
        ScrollView {
          content(tall)
            .pressesAtOnce()
            .onGeometryChange(for: Edges.self) {
              let frame = $0.frame(in: .named(ScrollSpace.name))
              return Edges(
                height: frame.height, room: tall, more: frame.maxY > tall + 1,
                atTop: frame.minY > -1
              )
            } action: { new in
              (sight.height, sight.room) = (new.height, new.room)
              (more, atTop) = (new.more, new.atTop)
            }
        }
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
        .coordinateSpace(.named(ScrollSpace.name))
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        foot.background(alignment: .bottom) {
          VStack(spacing: 0) {
            LinearGradient(
              colors: [ground.opacity(0), ground], startPoint: .top, endPoint: .bottom
            )
            .frame(height: StageNumbers.fadeOverFoot)
            ground
          }
          .padding(.top, -StageNumbers.fadeOverFoot)
          .opacity(more ? 1 : 0)
          .allowsHitTesting(false)
        }
      }
      .mask {
        VStack(spacing: 0) {
          LinearGradient(
            colors: [.black.opacity(atTop ? 1 : 0), .black], startPoint: .top, endPoint: .bottom
          )
          .frame(height: StageNumbers.fadeUnderClock)
          Color.black
        }
      }
      .ignoresSafeArea(.container, edges: .bottom)
    }
  }

  enum ScrollSpace { static let name = "scrolling" }

  /// Where the first row or control of a page ends, in its column.
  struct EndOfFirst: PreferenceKey {
    static let defaultValue: Double? = nil

    static func reduce(value: inout Double?, nextValue: () -> Double?) {
      value = [value, nextValue()].compactMap { $0 }.min()
    }
  }

  extension View {
    /// One row or control, and at large text its page has to know where it ends.
    func endsOne(_ isOne: Bool) -> some View {
      background {
        if isOne {
          GeometryReader {
            Color.clear.preference(
              key: EndOfFirst.self, value: $0.frame(in: .named(PageView.column)).maxY)
          }
        }
      }
    }
  }

  private struct Edges: Equatable {
    let height: Double
    let room: Double
    let more: Bool
    let atTop: Bool
  }
#endif
