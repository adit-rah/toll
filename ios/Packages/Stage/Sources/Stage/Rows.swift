#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI
  import Words

  struct RowsView: View {
    let rows: [Promises.Row]
    let context: Context

    var body: some View {
      let timed = rows.contains { $0.time != nil }
      return VStack(spacing: 0) {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
          if index > 0 {
            context.palette.rowLine.color.frame(height: Metrics.Row.line)
          }
          RowView(row: row, index: index, count: rows.count, timed: timed, context: context)
        }
      }
    }
  }

  struct RowView: View {
    let row: Promises.Row
    let index: Int
    let count: Int
    /// Some row beside this one has a time, so they all keep the column for it.
    var timed = false
    let context: Context
    @ScaledMetric(relativeTo: .body) private var timeWidth = 84.0
    @State private var dragged = 0.0

    private var height: Double {
      row.detail == nil ? Metrics.Row.oneLine : Metrics.Row.twoLines
    }

    /// A one-line row is as tall as its touch target asks, unless the words are large.
    private var roomy: Bool { row.detail != nil || context.text.isAccessibility }

    var body: some View {
      HStack(spacing: 12) {
        if row.mark == .handle { handle }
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
      .padding(.vertical, roomy ? Metrics.Row.aboveAndBelow : 4)
      .frame(minHeight: height)
      .offset(y: dragged)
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
      HStack(spacing: 12) {
        mark
        if Fit.timeAboveName(context.text) {
          VStack(alignment: .leading, spacing: 0) {
            if let time = row.time { Say(time, .name, tabular: true) }
            Say(row.name, row.time == nil ? .name : .body)
            if let detail = row.detail { Say(detail, .small) }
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
            HStack(spacing: 12) {
              names.fixedSize()
              Spacer(minLength: 0)
              end.fixedSize()
            }
            HStack(spacing: 12) {
              VStack(alignment: .leading, spacing: 2) {
                names
                end
              }
              Spacer(minLength: 0)
            }
          }
        }
        if arrow { Image(systemName: "chevron.right").imageScale(.small).fontWeight(.semibold) }
      }
      .frame(maxWidth: .infinity, minHeight: Metrics.tap, alignment: .leading)
      .multilineTextAlignment(.leading)
    }

    private var names: some View {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 6) {
          if row.locked {
            Image(systemName: "lock.fill").imageScale(.small).accessibilityHidden(true)
          }
          Say(row.name, .name)
        }
        if let detail = row.detail { Say(detail, .small) }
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
        if let value { Say(value, .body, tabular: true) }
      case .tick(let on):
        Image(systemName: on ? "checkmark.circle.fill" : "circle").imageScale(.large)
      case .apps(let shown, let more):
        HStack(spacing: 4) {
          AppIcons(shown: shown, context: context)
          if let more { Say(more, .small) }
        }
      case .button(let label):
        Say(label, .small)
          .padding(.horizontal, 12)
          .frame(minHeight: 36)
          .background(Outline(color: context.palette.secondButtonLine.color, corner: 10))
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
      case .handle, nil: EmptyView()
      }
    }

    private var handle: some View {
      let words = StageWords()
      return Image(systemName: "line.3.horizontal")
        .frame(width: Metrics.tap, height: Metrics.tap, alignment: .leading)
        .contentShape(Rectangle())
        .keepsDrags()
        .gesture(
          DragGesture()
            .onChanged { dragged = $0.translation.height }
            .onEnded { value in
              dragged = 0
              let target = Fit.moveTarget(
                from: index, dragged: value.translation.height, row: height, count: count)
              if target != index { context.send(.move(row.id, to: target)) }
            }
        )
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

  /// On is a white track with a tick in its knob, so it never rests on color.
  struct Switch: ToggleStyle {
    let context: Context

    func makeBody(configuration: Configuration) -> some View {
      Button {
        configuration.isOn.toggle()
      } label: {
        let on = configuration.isOn
        HStack(spacing: 12) {
          configuration.label
          Capsule()
            .fill(on ? context.ink : context.palette.cardLine.color)
            .frame(width: 52, height: 32)
            .overlay(alignment: on ? .trailing : .leading) {
              Circle()
                .fill(on ? context.behind : context.ink)
                .overlay {
                  if on {
                    Image(systemName: "checkmark")
                      .font(.system(size: StageNumbers.knobTick, weight: .bold))
                      .foregroundStyle(context.ink)
                  }
                }
                .padding(3)
            }
            .frame(minWidth: Metrics.tap, minHeight: Metrics.tap)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(Pressed())
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isToggle)
      .accessibilityAction { configuration.isOn.toggle() }
    }
  }

  extension EnvironmentValues {
    /// Draws the icons of the apps the night locks, as many as it's asked for. Only iPhone can, so
    /// without it stand-ins hold their places.
    @Entry public var nightIcons: (@MainActor (Int) -> AnyView)?
  }

  struct AppIcons: View {
    let shown: Int
    let context: Context
    /// The night's own apps, which are the only ones iPhone is asked to draw.
    var night = false
    @Environment(\.nightIcons) private var icons

    var body: some View {
      Group {
        if night, let icons {
          icons(shown)
        } else {
          HStack(spacing: 4) {
            ForEach(0..<max(0, shown), id: \.self) { index in
              if night { standIn(index) } else { place }
            }
          }
        }
      }
      .accessibilityHidden(true)
    }

    private var place: some View {
      RoundedRectangle(cornerRadius: 7, style: .continuous)
        .fill(context.palette.cardLine.color)
        .frame(width: 28, height: 28)
    }

    private func standIn(_ index: Int) -> some View {
      place.overlay {
        Image(systemName: StageNumbers.standInIcons[index % StageNumbers.standInIcons.count])
          .font(.system(size: StageNumbers.standInGlyph, weight: .semibold))
          .foregroundStyle(context.ink)
      }
    }
  }

  struct AppNamesView: View {
    let shown: Int
    let more: Phrase?
    let context: Context

    var body: some View {
      HStack(spacing: 8) {
        AppIcons(shown: shown, context: context, night: context.night)
        if let more { Say(more, .small) }
      }
    }
  }
#endif
