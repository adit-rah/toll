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

  /// The land's color from its first words down, until the windows end in it themselves.
  struct LandGround: View {
    let color: Color
    let begins: Double

    var body: some View {
      VStack(spacing: 0) {
        Color.clear.frame(height: max(0, begins - StageNumbers.fadeOverFoot - Metrics.Space.near))
        LinearGradient(colors: [color.opacity(0), color], startPoint: .top, endPoint: .bottom)
          .frame(height: StageNumbers.fadeOverFoot)
        color
      }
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
    /// Whether it's longer than its room.
    @Binding var isLong: Bool
    /// Given how tall it has to be at least.
    let content: (Double) -> Content
    let foot: Foot
    @State private var more = false
    @State private var atTop = true
    /// What grows at the end stays in sight, such as the line being written.
    private let keepsEnd: Bool
    /// Before that the page shows its question.
    @State private var writing = false
    @State private var position: ScrollPosition

    /// `from` is how far it was when they left it.
    init(
      turnedOver: Int, from: Double, keepsEnd: Bool, ground: Color,
      scrolled: @escaping (Double) -> Void, isLong: Binding<Bool>,
      @ViewBuilder content: @escaping (Double) -> Content, @ViewBuilder foot: () -> Foot
    ) {
      (self.turnedOver, self.ground, self.scrolled) = (turnedOver, ground, scrolled)
      (self.content, self.foot, self.keepsEnd) = (content, foot(), keepsEnd)
      _isLong = isLong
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
                isLong: frame.height > tall + 1, more: frame.maxY > tall + 1, atTop: frame.minY > -1
              )
            } action: { new in
              (isLong, more, atTop) = (new.isLong, new.more, new.atTop)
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

  private struct Edges: Equatable {
    let isLong: Bool
    let more: Bool
    let atTop: Bool
  }
#endif
