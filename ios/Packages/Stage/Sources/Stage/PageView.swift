#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// The sizes of the phone and the words, which decide where everything goes.
  struct Room {
    let width: Double
    let height: Double
    let safeTop: Double
    let safeBottom: Double
    let text: TextSize

    var between: Double { width - Metrics.margin * 2 }
    var screen: Double { height + safeTop + safeBottom }

    func pictureHeight(_ page: Page) -> Double {
      if page.layout == .list { return 0 }
      // Awake at night and on paper there's only the color of the page.
      if text.dropsPicture || page.light != .usual { return 0 }
      return page.layout == .above ? Fit.pictureHeight(screen: screen, text) : screen
    }
  }

  /// Where the page on show put its words, in the screen's points.
  struct SkyFrames: Equatable {
    var words: CGRect?
    var anchoredTop: Double?
  }

  /// The words and buttons of one page, in its layout. The picture and tabs are drawn around it.
  struct PageView: View {
    let page: Page
    let room: Room
    let context: Context
    let leave: () -> Void
    let ink: SkyInk?
    @Binding var frames: SkyFrames

    /// How tall the words and choices are, the buttons under them, and the room for both.
    @State private var list = 0.0
    @State private var buttons = 0.0
    @State private var space = 0.0
    @State private var anchoredHeight = 0.0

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

    var body: some View {
      let arranged = arrangement
      let pinned =
        !arranged.choosing || Fit.buttonsStay(list: list, buttons: buttons, room: space)
      VStack(spacing: 0) {
        above
        VStack(spacing: 0) {
          // With nothing but the buttons below the edge, no fade: a faded button looks switched off.
          Scrolling(spare: pinned ? 0 : buttons, scrolled: context.scrolled) {
            content(arranged, bottomInside: !pinned)
          }
          if pinned { bottom(arranged, inside: false) }
        }
        .onGeometryChange(for: Double.self) {
          $0.size.height
        } action: {
          space = $0
        }
      }
      .foregroundStyle(context.ink)
      // Buttons keep their own taps. Anything else closes a page that says so.
      .contentShape(Rectangle())
      .gesture(TapGesture().onEnded(leave), isEnabled: closing != nil)
      .coordinateSpace(.named(Self.space))
      // A short fade, with or without Reduce Motion, so the words never snap from dark to light.
      .animation(.easeInOut(duration: StageNumbers.fade), value: ink)
    }

    /// The page's own buttons and the small words under them.
    @ViewBuilder private func bottom(_ arranged: Arrangement, inside: Bool) -> some View {
      let fineStays = page.finePrint != nil && !context.text.isAccessibility
      if !arranged.pinned.isEmpty || fineStays || closing != nil {
        VStack(spacing: 12) {
          if !arranged.pinned.isEmpty {
            ButtonStack(
              buttons: arranged.pinned, sideBySide: arranged.sideBySide, context: context)
          }
          if let fine = page.finePrint, !context.text.isAccessibility { small(fine) }
          if let words = closing {
            Button(action: leave) {
              small(words).frame(maxWidth: .infinity, minHeight: Metrics.tap)
            }
            .buttonStyle(Pressed())
          }
        }
        .padding(.horizontal, inside ? 0 : Metrics.margin)
        .padding(.top, 12)
        .padding(.bottom, page.tab == nil ? 0 : Metrics.Gap.aboveTabs)
        .onGeometryChange(for: Double.self) {
          $0.size.height
        } action: {
          buttons = $0
        }
      }
    }

    private var closing: Phrase? {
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
        if let way = page.wayOut, closing == nil {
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

    private func content(_ arranged: Arrangement, bottomInside: Bool) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        if arranged.centered && !arranged.atTop { Spacer(minLength: 0) }
        VStack(alignment: arranged.centered ? .center : .leading, spacing: 0) {
          // Under a way out, the small button is up in its bar.
          header(
            centered: arranged.centered, lead: arranged.leadLast ? nil : page.lead,
            corner: page.wayOut == nil || closing != nil ? arranged.corner : nil)
          blocks(arranged.top, after: page.lead != nil ? .text : page.title != nil ? .title : nil)
        }
        .onGeometryChange(for: CGRect.self, of: measured) {
          frames.words = $0
          list = $0.height + Metrics.Gap.wordsToWhatTheyIntroduce + anchoredHeight
        }
        .frame(maxWidth: .infinity, alignment: arranged.centered ? .center : .leading)
        .multilineTextAlignment(arranged.centered ? .center : .leading)
        .foregroundStyle(wordsSitOnSky ? onSky : context.ink)
        if page.parts.contains(where: { if case .dragToLock = $0 { true } else { false } }) {
          DragHandle(screen: room.width, pull: context.pull)
        } else if arranged.leadLast {
          Color.clear.frame(height: Metrics.Gap.wordsToWhatTheyIntroduce)
        } else {
          Spacer(minLength: Metrics.Gap.wordsToWhatTheyIntroduce)
        }
        if !arranged.anchored.isEmpty {
          VStack(alignment: .leading, spacing: 0) {
            blocks(arranged.anchored, after: nil)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.bottom, page.layout == .home ? (arranged.pinned.isEmpty ? 16 : 20) : 16)
          .onGeometryChange(for: CGRect.self, of: measured) {
            frames.anchoredTop = $0.minY
            anchoredHeight = $0.height
            list = (frames.words?.height ?? 0) + Metrics.Gap.wordsToWhatTheyIntroduce + $0.height
          }
        }
        if bottomInside { bottom(arranged, inside: true) }
        after(arranged)
      }
      .padding(.horizontal, Metrics.margin)
    }

    /// What large text moves below the buttons, where it scrolls with them.
    @ViewBuilder private func after(_ arranged: Arrangement) -> some View {
      VStack(spacing: Metrics.Gap.aThingAndItsWords) {
        if arranged.leadLast, let lead = page.lead { Say(lead, .lead) }
        if context.text.isAccessibility, let fine = page.finePrint { small(fine) }
      }
      .frame(maxWidth: .infinity)
      .multilineTextAlignment(.center)
    }

    @ViewBuilder private func header(centered: Bool, lead: Phrase?, corner: PageButton?)
      -> some View
    {
      let lit = SkySpan.of(context.now, home: page.layout == .home) != nil && !context.night
      let width =
        wordsSitOnSky && room.pictureHeight(page) > 0 && !centered
        ? Fit.wordsOnSky(screen: room.width, lightIsUp: lit, lightAt: Metrics.Light.center)
        : room.between
      if page.title != nil || lead != nil || corner != nil {
        VStack(alignment: centered ? .center : .leading, spacing: Metrics.Gap.aThingAndItsWords) {
          let layout =
            context.text.isAccessibility
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
          layout {
            if let title = page.title {
              Say(title, .title)
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(2)
            }
            if let corner {
              if !context.text.isAccessibility { Spacer(minLength: 0) }
              PageButtonView(button: corner, context: context, flush: true).fixedSize()
            }
          }
          if let lead { Say(lead, .lead) }
        }
        .frame(maxWidth: width, alignment: centered ? .center : .leading)
      }
    }

    private func blocks(_ blocks: [Block], after: BlockKind?) -> some View {
      ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
        let before = index == 0 ? after : blocks[index - 1].kind
        BlockView(block: block, context: context)
          .padding(.top, before.map { BlockKind.gap($0, block.kind) } ?? 0)
      }
    }
  }
#endif
