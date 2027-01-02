#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  /// One row: a time where the list has them, a name and what it says, a value, and what a tap does.
  struct RowView: View {
    let row: Pages.Row
    let index: Int
    let count: Int
    /// Some row beside this one has a time, so they all keep the column for it. On Tonight one without
    /// begins at the edge: it isn't one of the times.
    var timed = false
    /// Some row in the list has a handle.
    var arranged = false
    let context: Context
    let drag: (Int, _ by: Double?) -> Void
    @GestureState private var isDragged = false
    /// The column of the times, with the room after it.
    @ScaledMetric(relativeTo: .body) private var times = Metrics.Row.time
    @ScaledMetric(relativeTo: .body) private var timesComing = Metrics.Row.comingTime
    @ScaledMetric(relativeTo: .title3) private var headingLine = TypeStyle.heading.lineHeight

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
        case .nothing, .done: line.accessibilityElement(children: .ignore).accessibilityLabel(said)
        default:
          Button {
            touched()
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

    private func touched() {
      if let sends = row.sends { context.send(sends) }
    }

    private var line: some View {
      HStack(spacing: Metrics.Row.between) {
        mark
        if look.isLock {
          room(lock)
        } else if context.text.isAccessibility {
          room(
            VStack(alignment: .leading, spacing: 0) {
              if let time = row.time { Say(time, .body, tabular: true) }
              names.padding(
                .top, row.time == nil ? 0 : Gap.lines.between(.body, look.lines.name, context.text))
              valueUnder
              switch row.end {
              case .button(let label): smallButton(label).padding(.top, Metrics.Space.near)
              case .done(let words): done(words).padding(.top, Metrics.Space.near)
              default: EmptyView()
              }
            })
          Spacer(minLength: 0)
        } else {
          if timed, row.time != nil || !home { time }
          ViewThatFits(in: .horizontal) {
            HStack(spacing: Metrics.Row.between) {
              room(names).fixedSize()
              Spacer(minLength: 0)
              value.fixedSize()
            }
            HStack(spacing: 0) {
              room(
                VStack(alignment: .leading, spacing: 0) {
                  names
                  valueUnder
                })
              Spacer(minLength: 0)
            }
          }
        }
        if !look.isLock { end }
      }
      .frame(
        maxWidth: .infinity, minHeight: isWindowAlone ? Self.window.height : look.height,
        alignment: .leading)
    }

    /// Over the words and under them, not around a taller sign or picture beside them: every row of one
    /// line is as tall as the next.
    private func room(_ words: some View) -> some View {
      words.padding(.top, isWindowAlone || (look.isLock && index == 0) ? 0 : look.above)
        .padding(.bottom, isWindowAlone || (look.isLock && index == count - 1) ? 0 : look.below)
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
          AppIcons(shown: shown, context: context)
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

    /// Its arrow is beside its name, and the line under its words has the whole width.
    private var lock: some View {
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .top, spacing: Metrics.Row.between) {
          SignedLine(sign: row.locked ? .padlock : nil, words: row.name, style: .heading)
          Spacer(minLength: 0)
          end.frame(minHeight: headingLine)
        }
        if let detail = row.detail {
          Say(detail, .small).under(.heading, by: .blocks).foregroundStyle(context.secondInk)
        }
        if case .apps(let shown, let apps) = row.below, shown > 0 {
          AppIcons(shown: shown, apps: apps, large: true, context: context)
            .under(row.detail == nil ? .heading : .small, by: .words, as: nil)
        }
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
        // Beside large words it would leave them a word a line.
        if !context.text.isAccessibility { smallButton(label) }
      case .done(let words): if !context.text.isAccessibility { done(words) }
      case .nothing, .toggle: EmptyView()
      }
    }

    private static let smallBlock = 36.0

    /// As tall as the button it was, so nothing under it moves.
    private func done(_ words: Phrase) -> some View {
      SignedLine(sign: .check, words: words, style: .smallHeading)
        .frame(minHeight: Self.smallBlock)
    }

    private func smallButton(_ label: Phrase) -> some View {
      Say(label, .smallHeading)
        .padding(.horizontal, Metrics.Button.words)
        .frame(minHeight: Self.smallBlock)
        .blockFill(context, corner: Metrics.Corner.small)
    }

    private func switched(_ on: Bool) -> some View {
      Toggle(
        isOn: Binding(get: { on }, set: { _ in touched() })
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
          if index > 0 { context.send(row.sends(movedTo: index - 1)) }
        }
        .accessibilityAction(named: words.moveDown.text) {
          if index < count - 1 { context.send(row.sends(movedTo: index + 1)) }
        }
    }
  }
#endif
