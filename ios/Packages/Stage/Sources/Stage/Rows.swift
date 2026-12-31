#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// A name and the line under it, in a row, a block or under a window.
  struct TwoLines: View {
    let name: Phrase
    let detail: Phrase?
    let look: LinesLook
    var locked = false
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: Metrics.Space.close) {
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
    /// The column of the times, with the room after it.
    @ScaledMetric(relativeTo: .body) private var times = Metrics.Row.time
    @ScaledMetric(relativeTo: .body) private var timesComing = Metrics.Row.comingTime

    /// A friend's window before the name, and from it to the name.
    private static let window = CGSize(width: 48, height: 56)
    private static let afterWindow = 14.0

    private var home: Bool { context.layout == .home }
    private var look: RowLook {
      RowLook(row, night: context.night, home: home, arranged: arranged, context.text)
    }

    /// A window by itself is as tall as its row.
    private var isWindowAlone: Bool {
      if case .window = row.mark { count == 1 } else { false }
    }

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
        if look.isLock {
          lockOfApps
        } else if context.text.isAccessibility {
          VStack(alignment: .leading, spacing: 0) {
            if let time = row.time { Say(time, .body, tabular: true) }
            names.padding(
              .top, row.time == nil ? 0 : Gap.lines.between(.body, look.lines.name, context.text))
            valueUnder
          }
          Spacer(minLength: 0)
        } else {
          if timed { time }
          ViewThatFits(in: .horizontal) {
            HStack(spacing: Metrics.Row.between) {
              names.fixedSize()
              Spacer(minLength: 0)
              value.fixedSize()
            }
            HStack(spacing: 0) {
              VStack(alignment: .leading, spacing: 0) {
                names
                valueUnder
              }
              Spacer(minLength: 0)
            }
          }
        }
        end
      }
      .padding(.top, isWindowAlone ? 0 : look.above)
      .padding(.bottom, isWindowAlone ? 0 : look.below)
      .frame(
        maxWidth: .infinity, minHeight: isWindowAlone ? Self.window.height : look.height,
        alignment: .leading)
    }

    private var names: some View {
      TwoLines(
        name: row.name, detail: row.detail, look: look.lines, locked: row.locked, context: context)
    }

    /// What's coming on Tonight has quieter times. The room after them is part of the column.
    private var time: some View {
      ZStack(alignment: .leading) {
        Color.clear.frame(height: 1)
        if let time = row.time {
          Say(time, .body, tabular: true)
            .foregroundStyle(home ? context.secondInk : context.ink)
        }
      }
      .frame(width: (home ? timesComing : times) - Metrics.Row.between)
    }

    private var hasValue: Bool {
      switch row.end {
      case .nothing(let value), .opens(let value): value != nil
      case .apps: true
      default: false
      }
    }

    /// What it's set to, before the arrow.
    @ViewBuilder private var value: some View {
      switch row.end {
      case .nothing(let value?), .opens(let value?):
        Say(value, .small, tabular: true).foregroundStyle(context.secondInk)
      case .apps(let shown, let more):
        HStack(spacing: Metrics.Row.between) {
          AppIcons(shown: shown, large: look.isLock, context: context)
          if let more { Say(more, .small).foregroundStyle(context.secondInk) }
        }
      default: EmptyView()
      }
    }

    /// Where there's no room for it beside the name.
    @ViewBuilder private var valueUnder: some View {
      let above = row.detail == nil ? look.lines.name : look.lines.detail
      if hasValue {
        if case .apps = row.end {
          value.under(above, by: .blocks, as: nil)
        } else {
          value.under(above, by: .lines, as: .small)
        }
      }
    }

    private var lockOfApps: some View {
      VStack(alignment: .leading, spacing: 0) {
        Say(row.name, .heading)
        if let detail = row.detail {
          Say(detail, .small).under(.heading, by: .blocks).foregroundStyle(context.secondInk)
        }
        value.under(.small, by: .words, as: nil)
      }
      .multilineTextAlignment(.leading)
      .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// What a tap does, at the end of the line at every size of text.
    @ViewBuilder private var end: some View {
      switch row.end {
      case .opens, .apps:
        // At the largest sizes a timed row gives its arrow's room to the words.
        if row.time == nil || !context.text.isAccessibility {
          Arrow().foregroundStyle(context.secondInk)
        }
      case .leaves(let how): LeavesSign(how: how).foregroundStyle(context.secondInk)
      case .tick(let on): Tick(on: on, context: context)
      case .button(let label):
        Say(label, .smallHeading)
          .padding(.horizontal, Metrics.Button.words)
          .frame(minHeight: Self.smallBlock)
          .blockFill(context, corner: Metrics.Corner.small)
      case .nothing, .toggle: EmptyView()
      }
    }

    private static let smallBlock = 36.0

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
          .frame(width: Self.window.width, height: Self.window.height)
          .padding(.trailing, Self.afterWindow - Metrics.Row.between)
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
