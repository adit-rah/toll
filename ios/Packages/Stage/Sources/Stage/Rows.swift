#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// A name and the line under it, in a row, a block or under a window.
  struct TwoLines: View {
    let name: Phrase
    let detail: Phrase?
    let look: LinesLook
    var locked = false
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.Space.close) {
          if locked { Padlock() }
          Say(name, look.name)
        }
        if let detail {
          Say(detail, look.detail).under(look.name, by: look.gap)
            .foregroundStyle(context.secondInk)
        }
      }
      .multilineTextAlignment(.leading)
    }
  }

  extension View {
    /// The line between a row and the one over it. It's in the row's own height.
    func lineOver(_ index: Int, _ context: Context) -> some View {
      background(alignment: .top) {
        context.palette.line.color.frame(height: Metrics.Row.line).opacity(index > 0 ? 1 : 0)
      }
    }
  }

  struct RowsView: View {
    let rows: [Pages.Row]
    let context: Context
    @State private var lifted: Lifted?
    @State private var height = 0.0

    /// From one row to the next.
    private var step: Double { rows.isEmpty ? 0 : height / Double(rows.count) }

    var body: some View {
      let timed = rows.contains { $0.time != nil }
      let arranged = rows.contains { $0.mark == .handle || $0.mark == .fixed }
      let place = rows.firstIndex { $0.id == lifted?.id }
      return VStack(spacing: 0) {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
          let isLifted = index == place
          RowView(
            row: row, index: index, count: rows.count, timed: timed, arranged: arranged,
            context: context, drag: drag
          )
          .background {
            let isHeld = isLifted && lifted?.isHeld == true
            // There at once, so nothing under it shines through. It fades when it's let go.
            raised.opacity(isHeld ? 1 : 0).transaction { if isHeld { $0.animation = nil } }
          }
          .offset(y: isLifted ? lifted?.by ?? 0 : 0)
          .offset(y: place.map { step * Double(lifted?.away(index, place: $0) ?? 0) } ?? 0)
          // Not in what moves: the line stays where it is.
          .lineOver(index, context)
          .onePiece()
          .zIndex(isLifted ? 1 : 0)
        }
      }
      .onGeometryChange(for: Double.self) {
        $0.size.height
      } action: {
        height = $0
      }
    }

    /// A row that's lifted is a block, so what it covers is seen to be under it.
    private var raised: some View {
      let shape = RoundedRectangle(cornerRadius: Metrics.Block.corner, style: .continuous)
      return shape.fill(context.behind)
        .overlay { shape.fill(context.palette.block.color) }
        .padding(.horizontal, -Metrics.Space.medium)
    }

    /// `by` is nil once the finger is gone, also where iPhone took it away.
    private func drag(_ index: Int, by points: Double?) {
      let id = rows[index].id
      if lifted?.id != id || lifted?.isHeld != true {
        withAnimation(context.turns) { lifted = Lifted(id, at: index) }
      }
      guard let from = lifted?.from, let to = lifted?.to else { return }
      if let points {
        let to = Fit.moveTarget(from: from, dragged: points, row: step, count: rows.count)
        lifted?.by = points
        if lifted?.to != to { withAnimation(context.turns) { lifted?.to = to } }
        return
      }
      withAnimation(context.turns) {
        lifted?.isHeld = false
        lifted?.by = step * Double(to - from)
      } completion: {
        if lifted?.isHeld == false { lifted = nil }
      }
      if to != from { context.send(rows[index].sends(movedTo: to)) }
    }
  }
#endif
