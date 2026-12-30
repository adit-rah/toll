#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// What scrolls on a page: its words, its parts and what hangs from the bottom.
  extension PageView {
    func content(_ arranged: Arrangement, _ cut: Closing, bottomInside: Bool) -> some View {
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
          } action: { new in
            context.follow { overAnswers = new }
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
        } action: { new in
          context.follow { written = new }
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
          } action: { new in
            context.follow { anchoredHeight = new }
          }
        }
        if bottomInside { bottom(arranged, cut, inside: true) }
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
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Metrics.Space.close))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Metrics.Space.near))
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
      let named = zip(blocks.names, blocks.indices).map { (name: $0, index: $1) }
      return ForEach(named, id: \.name) { _, index in
        let (block, before) = (blocks[index], index == 0 ? after : blocks[index - 1].kind)
        BlockView(block: block, context: context)
          .padding(
            .top, before.map { BlockKind.gap($0, block.kind) - (index == 0 ? closer : 0) } ?? 0
          )
          .onePiece()
      }
    }
  }
#endif
