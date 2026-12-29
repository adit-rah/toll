#if canImport(SwiftUI)
  import Look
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
    @State private var written = 0.0
    @State private var buttons = 0.0
    @State private var space = 0.0
    @State private var anchoredHeight = 0.0
    /// The words over a question's answers.
    @State private var overAnswers = 0.0

    nonisolated private static let space = "page"

    private var arrangement: Arrangement {
      .of(page, context.light, context.text, width: room.between)
    }

    /// Words on the sky take the ink the window asks for, unless the picture has made way for them.
    private var onSky: Color {
      guard room.pictureHeight(page) > 0 else { return context.ink }
      return switch ink {
      case .light: Colors.text.color
      case .dark: Colors.textOnDaySky.color
      case .locked: LightLevel.locked.palette.textOnSky.color
      case nil: context.palette.textOnSky.color
      }
    }

    private var wordsSitOnSky: Bool { page.layout == .home || page.layout == .whole }

    private var list: Double {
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

    private func lowered(_ arranged: Arrangement) -> Double {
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
          Scrolling(turnedOver: context.turnedOver, scrolled: context.scrolled) {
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
        } action: {
          space = $0
        }
      }
      .padding(.bottom, margin - cut.bottomMargin + gap)
      .foregroundStyle(context.ink)
      // Buttons keep their own taps. Anything else closes a page that says so.
      .contentShape(Rectangle())
      .gesture(TapGesture().onEnded(leave), isEnabled: closingWords != nil)
      .coordinateSpace(.named(Self.space))
      // A short fade, with or without Reduce Motion, so the words never snap from dark to light.
      .animation(.easeInOut(duration: StageNumbers.fade), value: ink)
    }

    private func closing(_ arranged: Arrangement) -> Closing {
      guard written > 0, buttons > 0, space > 0 else { return .none }
      let drawn = Closing.Drawn.of(
        page, arranged, context.night, context.text, width: room.between, margin: margin)
      return .of(over: list + buttons - space, drawn, context.text)
    }

    /// The page's own buttons and the small words under them.
    @ViewBuilder private func bottom(_ arranged: Arrangement, _ cut: Closing, inside: Bool)
      -> some View
    {
      let fineStays = page.finePrint != nil && !context.text.isAccessibility
      if !arranged.pinned.isEmpty || fineStays || closingWords != nil {
        VStack(spacing: 12) {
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
        .padding(.top, 12 - topCut(arranged, cut))
        .padding(.bottom, page.tab == nil ? 0 : Metrics.Gap.aboveTabs)
        .onGeometryChange(for: Double.self) {
          [lost = topCut(arranged, cut) + cut.betweenButtons + cut.wordsButtons] in
          $0.size.height + lost
        } action: {
          buttons = $0
        }
        .onGeometryChange(for: CGRect.self, of: measured) { frames.buttonsTop = $0.minY }
      }
    }

    /// The gap before the buttons is two: the one above them in the page, which closes first, and
    /// their own.
    private func topCut(_ arranged: Arrangement, _ cut: Closing) -> Double {
      max(0, cut.beforeButtons - Closing.Drawn.above(page, arranged))
    }

    private var closingWords: Phrase? {
      if case .anywhere(let words) = page.wayOut { words } else { nil }
    }

    private func small(_ words: Phrase) -> some View {
      Say(words, .small).multilineTextAlignment(.center)
    }

    /// iPhone measures off the main actor, so this takes what it needs with it.
    private var measured: @Sendable (GeometryProxy) -> CGRect {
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
          .padding(.top, 5)
          .padding(.bottom, 8)
        } else {
          Color.clear.frame(height: 17)
        }
      }
      if page.layout == .above, room.pictureHeight(page) > 0 {
        let kept = room.pictureHeight(page) + 32 - room.safeTop
        bar.frame(height: max(page.wayOut == nil ? 17 : 57, kept), alignment: .top)
      } else {
        bar
      }
    }

    private func content(_ arranged: Arrangement, _ cut: Closing, bottomInside: Bool) -> some View {
      let above = min(cut.beforeButtons, Closing.Drawn.above(page, arranged))
      let anchoredCut = arranged.anchored.isEmpty ? 0 : above
      let spacerCut = arranged.anchored.isEmpty ? above : 0
      let lower = lowered(arranged)
      let words = arranged.answers?.start ?? arranged.top.count
      let over: BlockKind? = page.lead != nil ? .text : page.title != nil ? .title : nil
      return VStack(alignment: .leading, spacing: 0) {
        if arranged.centered && !arranged.atTop { Spacer(minLength: 0) }
        VStack(alignment: arranged.centered ? .center : .leading, spacing: 0) {
          VStack(alignment: arranged.centered ? .center : .leading, spacing: 0) {
            // Under a way out, the small button is up in its bar.
            header(
              centered: arranged.centered, lead: arranged.leadLast ? nil : page.lead,
              corner: page.wayOut == nil || closingWords != nil ? arranged.corner : nil,
              closer: cut.underTitle)
            VStack(alignment: arranged.centered ? .center : .leading, spacing: 0) {
              blocks(
                Array(arranged.top.prefix(words)), after: over,
                closer: cut.beforeParts + Fit.closerUnderTitle(page))
            }
            .skyWords(measured)
          }
          .onGeometryChange(for: Double.self) {
            $0.size.height
          } action: {
            overAnswers = $0
          }
          // A question's answers come down together, to where a thumb reaches the first.
          VStack(alignment: arranged.centered ? .center : .leading, spacing: 0) {
            blocks(
              Array(arranged.top.dropFirst(words)),
              after: words == 0 ? over : arranged.top[words - 1].kind,
              closer: (words == 0 ? cut.beforeParts : 0) - lower)
          }
          .skyWords(measured)
        }
        .skyWords(into: $frames)
        .onGeometryChange(for: Double.self) {
          [lost = cut.underTitle + cut.beforeParts - lower] in
          $0.size.height + lost
        } action: {
          written = $0
        }
        .frame(maxWidth: .infinity, alignment: arranged.centered ? .center : .leading)
        .multilineTextAlignment(arranged.centered ? .center : .leading)
        .foregroundStyle(wordsSitOnSky ? onSky : context.ink)
        if page.parts.contains(where: { if case .dragToLock = $0 { true } else { false } }) {
          DragHandle(screen: room.width, pull: context.pull)
        } else if arranged.leadLast {
          Color.clear.frame(height: Metrics.Gap.wordsToWhatTheyIntroduce)
        } else {
          let least = Fit.gapAboveList(
            content: list + buttons - cut.total, room: space, page.layout, context.text)
          // Large words take the picture from behind them. A page about a window shows it below.
          if room.pictureHeight(page) == 0, Fit.isAboutWindow(page), let picture = page.picture {
            WindowInRoom(picture: picture, context: context)
              .standsInWhatScrolls()
              .frame(minHeight: least - spacerCut, maxHeight: .infinity)
          } else {
            Spacer(minLength: least - spacerCut)
          }
        }
        if !arranged.anchored.isEmpty {
          VStack(alignment: .leading, spacing: 0) {
            blocks(arranged.anchored, after: nil)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.bottom, Closing.Drawn.under(page, arranged) - anchoredCut)
          .onGeometryChange(for: CGRect.self, of: measured) { frames.anchoredTop = $0.minY }
          .onGeometryChange(for: Double.self) {
            $0.size.height + anchoredCut
          } action: {
            anchoredHeight = $0
          }
        }
        if bottomInside { bottom(arranged, cut, inside: true).standsInWhatScrolls() }
        after(arranged)
      }
      .padding(.horizontal, Metrics.margin)
    }

    /// What large text moves below the buttons, where it scrolls with them.
    @ViewBuilder private func after(_ arranged: Arrangement) -> some View {
      VStack(spacing: Metrics.Gap.aThingAndItsWords) {
        if arranged.leadLast, let lead = page.lead { Say(lead, .lead) }
        if context.text.isAccessibility, !arranged.fineFirst, let fine = page.finePrint {
          small(fine)
        }
      }
      .frame(maxWidth: .infinity)
      .multilineTextAlignment(.center)
    }

    @ViewBuilder private func header(
      centered: Bool, lead: Phrase?, corner: PageButton?, closer: Double
    ) -> some View {
      let lit = SkySpan.of(context.now, home: page.id == .tonight) != nil && !context.night
      let width =
        wordsSitOnSky && room.pictureHeight(page) > 0 && !centered
        ? Fit.wordsOnSky(
          screen: room.width, lightIsUp: lit, lightAt: Metrics.Light.center,
          lightUnder: Fit.lightHangsUnder(page))
        : room.between
      if page.title != nil || lead != nil || corner != nil {
        let apart = Metrics.Gap.aThingAndItsWords - closer
        VStack(alignment: centered ? .center : .leading, spacing: apart) {
          let layout =
            context.text.isAccessibility
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
          layout {
            if let title = page.title {
              Say(title, .title)
                .skyWords(measured)
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(2)
            }
            if let corner {
              if !context.text.isAccessibility { Spacer(minLength: 0) }
              // On the title's line, adding no height. At large sizes it has a line of its own.
              PageButtonView(button: corner, context: context, flush: true)
                .fixedSize()
                .frame(height: context.text.isAccessibility ? nil : TypeStyle.title.lineHeight)
            }
          }
          if let lead { Say(lead, .lead).skyWords(measured) }
        }
        .frame(maxWidth: width, alignment: centered ? .center : .leading)
      }
    }

    /// `closer` comes off the gap before the first.
    private func blocks(_ blocks: [Block], after: BlockKind?, closer: Double = 0) -> some View {
      ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
        let before = index == 0 ? after : blocks[index - 1].kind
        BlockView(block: block, context: context)
          .standsInWhatScrolls(blank: block.blank)
          .padding(
            .top, before.map { BlockKind.gap($0, block.kind) - (index == 0 ? closer : 0) } ?? 0)
      }
    }
  }
#endif
