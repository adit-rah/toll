#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// The words and buttons of one page, each where `Column` says. The view and the tabs are drawn around
  /// it.
  struct PageView: View {
    let page: Page
    let room: Room
    let context: Context
    let leave: () -> Void
    /// The ink the window asks for, where words stand on its sky.
    let onSky: Color
    /// Whether they read there yet, while the hour turns.
    let showsSkyWords: Bool
    @Binding var frames: SkyFrames
    /// Until it's measured the buttons under a list of choices wait after the last of them: held in sight
    /// before the choices are, one gets tapped unread.
    @State private var sight = InSight()
    /// The level it has had since it came, for as long as it's open.
    @State private var has: Stood?

    private var arrangement: Arrangement {
      .of(page, context.light, context.text, width: room.between)
    }

    var body: some View {
      let arranged = arrangement
      let stays = arranged.staysPut(sight)
      let foot = stays ? arranged.pinned : []
      let hangs = arranged.anchored + (stays ? [] : arranged.pinned)
      let pieces = arranged.top.map { piece($0) } + hangs.map { piece($0, hangs: true) }
      let footPieces = foot.map { piece($0) }
      let land = arranged.land(page.layout, stays: stays)
      VStack(spacing: 0) {
        if page.hasWayOutBar, let way = page.wayOut {
          WayOutBar(
            way: way, step: page.step, corner: arranged.corner, context: context, ink: onSky,
            top: room.safeTop, leave: leave
          )
          .frame(height: Metrics.tap)
          .comesWithTheSky(showsSkyWords)
        }
        Scrolling(
          turnedOver: context.turnedOver, from: context.scrolledTo, keepsEnd: page.endsInWriting,
          ground: context.behind, scrolled: context.scrolled, sight: $sight
        ) { least in
          PageColumn(
            ends: Column.ends(
              of: page, pieces, over: footPieces, in: room, night: context.light.isNight,
              has: has.flatMap { $0.room == room ? $0.level : nil }),
            least: least
          ) {
            blocks(
              arranged.top, pieces, from: 0, land: land == .top ? 0 : nil,
              ink: page.layout == .home ? onSky : nil)
            blocks(
              hangs, pieces, from: arranged.top.count,
              land: land == .hangs ? 0 : nil,
              buttons: stays ? nil : arranged.anchored.count)
          }
          .coordinateSpace(.named(Self.column))
          .padding(.horizontal, Metrics.margin)
          .onGeometryChange(for: Double.self) { [moves = page.layout == .home] in
            moves ? max(0, -$0.frame(in: .named(ScrollSpace.name)).minY) : 0
          } action: {
            frames.scrolled = $0
          }
        } foot: {
          if !foot.isEmpty {
            PageColumn(ends: Column.ends(of: page, foot: footPieces, in: room), least: 0) {
              blocks(foot, footPieces, from: 0)
            }
            .padding(.horizontal, Metrics.margin)
            .onGeometryChange(for: Double.self) {
              $0.size.height
            } action: { [isLand = land == .foot, first = footPieces[0].empty.above] tall in
              if isLand { begins(room.screen - tall + first) }
            }
          } else {
            Color.clear.frame(height: page.tab == nil ? 0 : room.tabs)
          }
        }
      }
      .skyWords(into: $frames)
      .onPreferenceChange(EndOfFirst.self) { [sight = $sight] in sight.wrappedValue.firstEnds = $0 }
      .onChange(of: stays) { sight.buttonsBegin = stays ? nil : -.infinity }
      .foregroundStyle(context.ink)
      // Buttons keep their own taps. Anything else closes a page that says so.
      .contentShape(Rectangle())
      .gesture(TapGesture().onEnded(leave), isEnabled: page.wayOut != nil && !page.hasWayOutBar)
      // A short fade, with or without Reduce Motion, so the words never snap from dark to light.
      .animation(.fades, value: onSky)
    }

    nonisolated static let column = "column"

    private func piece(_ block: Block, hangs: Bool = false) -> Column.Piece {
      Column.Piece(
        block.kind, block.empty(context.text, context.light, on: page.layout), hangs: hangs)
    }

    /// Its first letter on the land was found here.
    private func begins(_ first: Double) {
      let land = MeasuredLand(first, on: page, in: room)
      has = Stood(room: room, level: land.level)
      context.follow { frames.land = land }
    }

    /// iPhone measures off the main actor, so this takes what it needs with it.
    private var measured: @Sendable (GeometryProxy) -> CGRect {
      let top = room.top(page)
      return { $0.frame(in: .named(Self.column)).offsetBy(dx: Metrics.margin, dy: top) }
    }

    /// `land` is the place among them of the first one that stands on the land, and `buttons` of the first
    /// of the page's own.
    private func blocks(
      _ blocks: [Block], _ pieces: [Column.Piece], from first: Int, land: Int? = nil,
      buttons: Int? = nil, ink: Color? = nil
    ) -> some View {
      let named = zip(blocks.names, blocks.indices).map { (name: $0, index: $1) }
      return ForEach(named, id: \.name) { _, index in
        let piece = pieces[first + index]
        BlockView(block: blocks[index], context: context, leave: leave)
          .skyWords(measured, isOn: ink != nil)
          .frame(maxWidth: .infinity, alignment: .leading)
          .multilineTextAlignment(.leading)
          .foregroundStyle(ink ?? context.ink)
          .comesWithTheSky(ink == nil || showsSkyWords)
          .onGeometryChange(for: Double?.self) { [top = room.top(page)] in
            index == land
              ? $0.frame(in: .named(Self.column)).minY + top + piece.empty.above : nil
          } action: { new in
            if let new { begins(new) }
          }
          .onGeometryChange(for: Double?.self) {
            index == buttons ? $0.frame(in: .named(Self.column)).minY : nil
          } action: {
            if index == buttons { sight.buttonsBegin = $0 }
          }
          .onePiece()
          .layoutValue(key: PieceKey.self, value: piece)
      }
    }
  }

  /// In another room, or with words of another size, a page finds its level anew.
  private struct Stood {
    let room: Room
    let level: Level
  }

  private struct PieceKey: LayoutValueKey {
    static let defaultValue = Column.Piece(.other, .none, hangs: false)
  }

  /// Puts each thing where `Column` says, all in one go: nothing on a page is measured first and moved
  /// after.
  struct PageColumn: SwiftUI.Layout {
    let ends: Column.Ends
    /// It's at least this tall, and what hangs goes to the bottom of that.
    let least: Double

    private func column(_ width: CGFloat?, _ things: Subviews) -> Column {
      let pieces = things.map { thing in
        var piece = thing[PieceKey.self]
        piece.height = thing.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        return piece
      }
      return Column(pieces, ends, room: least)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
      CGSize(width: proposal.width ?? 0, height: column(proposal.width, subviews).height)
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
      for (thing, top) in zip(subviews, column(bounds.width, subviews).tops) {
        thing.place(
          at: CGPoint(x: bounds.minX, y: bounds.minY + top),
          proposal: ProposedViewSize(width: bounds.width, height: nil))
      }
    }
  }
#endif
