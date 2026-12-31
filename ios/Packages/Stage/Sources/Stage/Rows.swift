#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  struct RowsView: View {
    let rows: [Pages.Row]
    let context: Context
    @State private var lifted: Lifted?
    @State private var height = 0.0

    /// From one row to the next.
    private var step: Double {
      rows.isEmpty ? 0 : (height + Metrics.Row.line) / Double(rows.count)
    }

    var body: some View {
      let timed = rows.contains { $0.time != nil }
      let arranged = rows.contains { $0.mark == .handle || $0.mark == .fixed }
      let place = rows.firstIndex { $0.id == lifted?.id }
      return VStack(spacing: Metrics.Row.line) {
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
          // The line over it stays where it is.
          .background(alignment: .top) {
            context.palette.line.color.frame(height: Metrics.Row.line)
              .offset(y: -Metrics.Row.line)
              .opacity(index > 0 ? 1 : 0)
          }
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

    /// A row that's lifted is a card, so what it covers is seen to be under it.
    private var raised: some View {
      RoundedRectangle(cornerRadius: Metrics.Corner.card, style: .continuous)
        .fill(context.behind)
        .overlay { Outline(color: context.palette.outline.color) }
        .padding(.horizontal, -Metrics.Card.inside)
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
      if to != from { context.send(.move(id, to: to)) }
    }
  }

  struct RowView: View {
    let row: Pages.Row
    let index: Int
    let count: Int
    /// Some row beside this one has a time, so they all keep the column for it.
    var timed = false
    /// Some row in the list has a handle.
    var arranged = false
    let context: Context
    let drag: (Int, _ by: Double?) -> Void
    @GestureState private var isDragged = false
    @ScaledMetric(relativeTo: .body) private var timeWidth = Metrics.Row.time

    private var height: Double {
      Fit.rowHeight(twoLines: row.detail != nil, arranged: arranged)
    }

    /// A one-line row is as tall as its touch target asks, unless the words are large.
    private var roomy: Bool { row.detail != nil || context.text.isAccessibility }

    var body: some View {
      HStack(spacing: Metrics.Row.between) {
        if row.mark == .handle {
          handle
        } else if arranged {
          Color.clear.frame(width: Metrics.tap, height: 1)
        }
        switch row.end {
        // The whole of the line is the switch, so a thumb at either side gets to it.
        case .toggle(let on): switched(on)
        case .nothing: line.accessibilityElement(children: .ignore).accessibilityLabel(said)
        default:
          Button {
            tap()
          } label: {
            line
          }
          .buttonStyle(Pressed())
          .accessibilityLabel(said)
          .accessibilityAddTraits(ticked ? .isSelected : [])
        }
      }
      .padding(.vertical, roomy ? Metrics.Row.aboveAndBelow : Metrics.Space.tight)
      .frame(minHeight: height)
    }

    private var said: String { Reading.row(row).label }
    private var ticked: Bool { row.end == .tick(true) }

    private func tap() {
      if case .tick(let on) = row.end {
        context.send(.toggle(row.id, !on))
      } else {
        context.send(.tap(row.id))
      }
    }

    private var line: some View {
      HStack(spacing: Metrics.Row.between) {
        mark
        if Fit.timeAboveName(context.text) {
          VStack(alignment: .leading, spacing: 0) {
            if let time = row.time { Say(time, .name, tabular: true) }
            Say(row.name, row.time == nil ? .name : .body)
            if let detail = row.detail { Say(detail, .small).foregroundStyle(context.secondInk) }
            end
          }
          Spacer(minLength: 0)
        } else {
          if let time = row.time {
            Say(time, row.strong ? .name : .body, tabular: true)
              .frame(width: timeWidth, alignment: .leading)
          } else if timed {
            Color.clear.frame(width: timeWidth, height: 1)
          }
          ViewThatFits(in: .horizontal) {
            HStack(spacing: Metrics.Row.between) {
              names.fixedSize()
              Spacer(minLength: 0)
              if Fit.hasEnd(row.end) { end.fixedSize() }
            }
            HStack(spacing: Metrics.Row.between) {
              VStack(alignment: .leading, spacing: Metrics.Space.hair) {
                names
                if Fit.hasEnd(row.end) { end }
              }
              Spacer(minLength: 0)
            }
          }
        }
        if arrow { Arrow().foregroundStyle(context.secondInk) }
      }
      .frame(maxWidth: .infinity, minHeight: Metrics.tap, alignment: .leading)
      .multilineTextAlignment(.leading)
    }

    private var names: some View {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: Metrics.Space.snug) {
          if row.locked {
            Padlock().imageScale(.small)
          }
          Say(row.name, .name)
        }
        if let detail = row.detail { Say(detail, .small).foregroundStyle(context.secondInk) }
      }
    }

    private var arrow: Bool {
      // At the largest sizes a timed row gives its arrow's room to the words.
      if Fit.timeAboveName(context.text), row.time != nil { return false }
      switch row.end {
      case .opens, .apps: return true
      default: return false
      }
    }

    @ViewBuilder private var end: some View {
      switch row.end {
      case .nothing(let value), .opens(let value):
        if let value {
          Say(value, .body, tabular: true).foregroundStyle(context.secondInk)
        }
      case .tick(let on):
        Tick(on: on, holder: .circle)
      case .apps(let shown, let more):
        HStack(spacing: Metrics.Space.tight) {
          AppIcons(shown: shown, context: context)
          if let more { Say(more, .small).foregroundStyle(context.secondInk) }
        }
      case .button(let label):
        Say(label, .small)
          .padding(.horizontal, Metrics.Button.words)
          .frame(minHeight: 36)
          .background(
            Outline(color: context.palette.outline.color, corner: Metrics.Corner.small))
      case .leaves(let how): LeavesSign(how: how).foregroundStyle(context.secondInk)
      case .toggle: EmptyView()
      }
    }

    private func switched(_ on: Bool) -> some View {
      Toggle(
        isOn: Binding(get: { on }, set: { context.send(.toggle(row.id, $0)) })
      ) {
        line
      }
      .toggleStyle(Switch(context: context))
      .accessibilityLabel(said)
    }

    @ViewBuilder private var mark: some View {
      switch row.mark {
      case .window(let window):
        context.window(.friend(window), false, [], [])
          .frame(width: 56, height: 64 * 1.1)
          .accessibilityHidden(true)
      case .slice(let kind):
        DaySwatch(kind: kind, context: context)
      case .handle, .fixed, nil: EmptyView()
      }
    }

    private var handle: some View {
      let words = StageWords()
      return Image(systemName: "line.3.horizontal")
        // Its place doesn't grow with the text: any larger, and it touches the name.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .frame(width: Metrics.tap, height: Metrics.tap, alignment: .leading)
        .contentShape(Rectangle())
        .keepsDrags()
        .gesture(
          // Not by the row's own points: it moves with the finger.
          DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isDragged) { _, isDragged, _ in isDragged = true }
            .onChanged { drag(index, $0.translation.height) }
        )
        .onChange(of: isDragged) { if !isDragged { drag(index, nil) } }
        .accessibilityElement()
        .accessibilityLabel(row.name.voice)
        .accessibilityAction(named: words.moveUp.text) {
          if index > 0 { context.send(.move(row.id, to: index - 1)) }
        }
        .accessibilityAction(named: words.moveDown.text) {
          if index < count - 1 { context.send(.move(row.id, to: index + 1)) }
        }
    }
  }
#endif
