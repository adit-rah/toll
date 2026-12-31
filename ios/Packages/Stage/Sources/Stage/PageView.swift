#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// The words and buttons of one page, in its layout. The picture and tabs are drawn around it.
  struct PageView: View {
    let page: Page
    let room: Room
    let context: Context
    let leave: () -> Void
    let ink: SkyInk?
    @Binding var frames: SkyFrames

    /// How tall the words and what's anchored under them are, the buttons under those, and the room
    /// for all of it, each as it would be with every gap open.
    @State var written = 0.0
    @State var buttons = 0.0
    @State var space = 0.0
    @State var anchoredHeight = 0.0
    /// The words over a question's answers.
    @State var overAnswers = 0.0

    nonisolated private static let space = "page"

    private var arrangement: Arrangement {
      .of(page, context.light, context.text, width: room.between)
    }

    /// Words on the sky take the ink the window asks for, unless the picture has made way for them.
    var onSky: Color {
      guard room.pictureHeight(page) > 0 else { return context.ink }
      return switch ink {
      case .light: Colors.text.color
      case .dark: Colors.textOnDaySky.color
      case .locked: LightLevel.locked.palette.textOnSky.color
      case nil: context.palette.textOnSky.color
      }
    }

    var wordsSitOnSky: Bool { page.layout == .home || page.layout == .whole }

    var list: Double {
      written > 0 ? written + Metrics.Gap.wordsToWhatTheyIntroduce + anchoredHeight : 0
    }

    /// What's left of the room with everything in it. Nil until the page is measured.
    private var spare: Double? { list > 0 && space > 0 ? space - list - buttons : nil }

    private func nightGap(_ arranged: Arrangement) -> Double {
      let bare = arranged.pinned.isEmpty && !arranged.anchored.isEmpty
      return Reach.nightGap(
        page, night: context.night, safeBottom: room.safeBottom, spare: spare,
        under: bare ? Closing.Drawn.under(page, arranged) : 0)
    }

    func lowered(_ arranged: Arrangement) -> Double {
      guard let answers = arranged.answers, let spare, overAnswers > 0 else { return 0 }
      return Reach.lowered(
        firstAnswer: space + margin - overAnswers - answers.toFirst, spare: spare)
    }

    private var margin: Double {
      page.tab == nil ? Fit.bottomPadding(safeBottom: room.safeBottom) : 0
    }

    var body: some View {
      let arranged = arrangement
      let cut = closing(arranged)
      let gap = nightGap(arranged)
      let fits = Fit.buttonsStay(
        list: list - cut.total, buttons: buttons, room: space)
      let pinned = !arranged.choosing || fits
      VStack(spacing: 0) {
        above
        VStack(spacing: 0) {
          Scrolling(
            turnedOver: context.turnedOver, from: context.scrolledTo, keepsEnd: page.endsInWriting,
            scrolled: context.scrolled
          ) {
            content(arranged, cut, bottomInside: !pinned)
          }
          // What's cut off mustn't run into the line over the tab.
          .padding(
            .bottom,
            page.tab != nil && (!pinned || arranged.pinned.isEmpty)
              ? Metrics.Gap.aThingAndItsWords : 0)
          if pinned { bottom(arranged, cut, inside: false) }
        }
        .onGeometryChange(for: Double.self) {
          $0.size.height - cut.bottomMargin + gap
        } action: { new in
          context.follow { space = new }
        }
      }
      .padding(.bottom, margin - cut.bottomMargin + gap)
      .foregroundStyle(context.ink)
      // Buttons keep their own taps. Anything else closes a page that says so.
      .contentShape(Rectangle())
      .gesture(TapGesture().onEnded(leave), isEnabled: closingWords != nil)
      .coordinateSpace(.named(Self.space))
      // A short fade, with or without Reduce Motion, so the words never snap from dark to light.
      .animation(.fades, value: ink)
    }

    private func closing(_ arranged: Arrangement) -> Closing {
      guard written > 0, buttons > 0, space > 0 else { return .none }
      let drawn = Closing.Drawn.of(
        page, arranged, context.night, context.text, width: room.between, margin: margin)
      return .of(over: list + buttons - space, drawn, context.text)
    }

    /// The page's own buttons and the small words under them.
    @ViewBuilder func bottom(_ arranged: Arrangement, _ cut: Closing, inside: Bool)
      -> some View
    {
      let fineStays = page.finePrint != nil && !context.text.isAccessibility
      if !arranged.pinned.isEmpty || fineStays || closingWords != nil {
        VStack(spacing: Metrics.Space.near) {
          if !arranged.pinned.isEmpty {
            ButtonStack(
              buttons: arranged.pinned, sideBySide: arranged.sideBySide, context: context,
              closer: cut.betweenButtons / Double(max(1, arranged.pinned.count - 1))
            )
            .environment(
              \.closedWords,
              cut.wordsButtons / Double(max(1, arranged.pinned.count { $0.kind == .words })))
          }
          if let fine = page.finePrint, !context.text.isAccessibility { small(fine) }
          if let words = closingWords {
            Button(action: leave) {
              small(words).frame(maxWidth: .infinity, minHeight: Metrics.tap)
            }
            .buttonStyle(Pressed())
          }
        }
        .padding(.horizontal, inside ? 0 : Metrics.margin)
        .padding(.top, Closing.Drawn.overButtons - topCut(arranged, cut))
        .padding(.bottom, page.tab == nil ? 0 : Metrics.Gap.aboveTabs)
        .onGeometryChange(for: Double.self) {
          [lost = topCut(arranged, cut) + cut.betweenButtons + cut.wordsButtons] in
          $0.size.height + lost
        } action: { new in
          context.follow { buttons = new }
        }
        .onGeometryChange(for: CGRect.self, of: measured) { frames.buttonsTop = $0.minY }
      }
    }

    /// The gap before the buttons is two: the one above them in the page, which closes first, and
    /// their own.
    private func topCut(_ arranged: Arrangement, _ cut: Closing) -> Double {
      max(0, cut.beforeButtons - Closing.Drawn.above(page, arranged))
    }

    var closingWords: Phrase? {
      if case .anywhere(let words) = page.wayOut { words } else { nil }
    }

    func small(_ words: Phrase) -> some View {
      Say(words, .small).multilineTextAlignment(.center)
    }

    /// iPhone measures off the main actor, so this takes what it needs with it.
    var measured: @Sendable (GeometryProxy) -> CGRect {
      let (space, top) = (Self.space, room.safeTop)
      return { $0.frame(in: .named(space)).offsetBy(dx: 0, dy: top) }
    }

    /// The way out and, under a picture, the room the picture takes.
    @ViewBuilder private var above: some View {
      let bar = VStack(spacing: 0) {
        if let way = page.wayOut, closingWords == nil {
          WayOutBar(
            way: way, step: page.step, corner: arrangement.corner, context: context, ink: onSky,
            leave: leave
          )
          .padding(.top, Metrics.Page.overWayOut)
          .padding(.bottom, Metrics.Space.close)
        } else {
          Color.clear.frame(height: StageNumbers.topInset)
        }
      }
      if page.layout == .above, room.pictureHeight(page) > 0 {
        let least = page.wayOut == nil ? StageNumbers.topInset : Metrics.Page.wayOut
        let kept = room.pictureHeight(page) + Metrics.Space.far - room.safeTop
        bar.frame(height: max(least, kept), alignment: .top)
      } else {
        bar
      }
    }
  }
#endif
