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

  /// The words and buttons of one page, in its layout. The picture and tabs are drawn around it.
  struct PageView: View {
    let page: Page
    let room: Room
    let context: Context
    let leave: () -> Void
    let deaf: Bool

    private var arrangement: Arrangement {
      .of(page, context.light, context.text, width: room.between)
    }

    /// Words on the sky take the sky's ink, unless the picture has made way for them.
    private var onSky: Color {
      let picture = room.pictureHeight(page) > 0
      return picture ? context.palette.textOnSky.color : context.ink
    }

    private var wordsSitOnSky: Bool { page.layout == .home || page.layout == .whole }

    var body: some View {
      let arranged = arrangement
      VStack(spacing: 0) {
        above
        Scrolling {
          content(arranged)
        }
        if !arranged.pinned.isEmpty {
          ButtonStack(buttons: arranged.pinned, sideBySide: arranged.sideBySide, context: context)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 12)
            .padding(.bottom, page.tab == nil ? 0 : Metrics.Gap.aboveTabs)
            .background(land)
            .allowsHitTesting(!deaf)
        }
      }
      .foregroundStyle(context.ink)
    }

    /// The way out and, under a picture, the room the picture takes.
    @ViewBuilder private var above: some View {
      let bar = VStack(spacing: 0) {
        if let way = page.wayOut {
          WayOutBar(way: way, step: page.step, ink: onSky, leave: leave)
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

    /// The near land under what hangs from the bottom of the home screen.
    private var land: Color {
      guard page.layout == .home, room.pictureHeight(page) > 0 else { return .clear }
      return NearLand.color(context.light)
    }

    private func content(_ arranged: Arrangement) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        if arranged.centered { Spacer(minLength: 0) }
        VStack(alignment: arranged.centered ? .center : .leading, spacing: 0) {
          header(centered: arranged.centered)
          blocks(arranged.top, after: page.lead != nil ? .text : page.title != nil ? .title : nil)
        }
        .frame(maxWidth: .infinity, alignment: arranged.centered ? .center : .leading)
        .multilineTextAlignment(arranged.centered ? .center : .leading)
        .foregroundStyle(wordsSitOnSky ? onSky : context.ink)
        Spacer(minLength: Metrics.Gap.wordsToWhatTheyIntroduce)
        if !arranged.anchored.isEmpty {
          VStack(alignment: .leading, spacing: 0) {
            blocks(arranged.anchored, after: nil)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.bottom, page.layout == .home ? (arranged.pinned.isEmpty ? 16 : 20) : 16)
          .background {
            if page.layout == .home, room.pictureHeight(page) > 0 {
              land
                .overlay(alignment: .top) {
                  LinearGradient(
                    colors: [land.opacity(0), land], startPoint: .top, endPoint: .bottom
                  )
                  .frame(height: Metrics.Page.pictureFade)
                  .offset(y: -Metrics.Page.pictureFade)
                }
                .padding(.horizontal, -Metrics.margin)
                .padding(.top, -16)
            }
          }
          .allowsHitTesting(!deaf)
        }
      }
      .padding(.horizontal, Metrics.margin)
    }

    @ViewBuilder private func header(centered: Bool) -> some View {
      let lit = context.now.lock.span != nil && !context.night
      let width =
        wordsSitOnSky && room.pictureHeight(page) > 0 && !centered
        ? Fit.wordsOnSky(screen: room.width, lightIsUp: lit, lightAt: Metrics.Light.center)
        : room.between
      if page.title != nil || page.lead != nil || page.corner != nil {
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
            if let corner = page.corner {
              if !context.text.isAccessibility { Spacer(minLength: 0) }
              PageButtonView(button: corner, context: context, flush: true).fixedSize()
            }
          }
          if let lead = page.lead { Say(lead, .lead) }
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

  /// Scrolls only when it has to, and then its last line fades so people see there's more.
  struct Scrolling<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var more = false

    var body: some View {
      GeometryReader { space in
        ScrollView {
          content.frame(minHeight: space.size.height, alignment: .top)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onScrollGeometryChange(for: Bool.self) { geometry in
          geometry.contentSize.height > geometry.visibleRect.maxY + 1
        } action: { _, below in
          more = below
        }
        .mask {
          VStack(spacing: 0) {
            Color.black
            LinearGradient(
              colors: [.black, more ? .clear : .black], startPoint: .top, endPoint: .bottom
            )
            .frame(height: StageNumbers.scrollFade)
          }
        }
      }
    }
  }
#endif
