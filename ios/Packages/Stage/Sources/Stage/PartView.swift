#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  struct BlockView: View {
    let block: Block
    let context: Context

    var body: some View {
      switch block {
      case .card(let card, let buttons):
        CardView(card: card, buttons: buttons, context: context)
      case .buttons(let buttons):
        ButtonStack(buttons: buttons, context: context)
      case .part(let part):
        PartView(part: part, context: context).keepsDrags(part.keepsDrags)
      }
    }
  }

  struct PartView: View {
    let part: Part
    let context: Context

    var body: some View {
      switch part {
      case .bigTime(let above, let value, let below, let locked, let opens):
        BigTimeView(
          above: above, value: value, below: below, locked: locked, opens: opens, context: context)
      case .heading(let words):
        Say(words, .heading).accessibilityAddTraits(.isHeader)
      case .smallHeading(let words):
        Say(words, .smallHeading).foregroundStyle(context.secondInk)
          .accessibilityAddTraits(.isHeader)
      case .words(let words): Say(words, .lead)
      case .note(let words):
        ZStack(alignment: .topLeading) {
          if context.stepsTimes { RoomOfLongest(words: words, context: context) }
          Say(words, .small)
        }
        .foregroundStyle(context.secondInk)
      case .warning(let words, let detail, let action):
        WarningView(words: words, detail: detail, action: action, context: context)
      case .rows(let rows): RowsView(rows: rows, context: context)
      case .choices(let id, let choices, let chosen, let many):
        ChoicesView(id: id, choices: choices, chosen: chosen, many: many, context: context)
      case .card(let card): CardView(card: card, buttons: [], context: context)
      case .steppers(let steppers): SteppersView(steppers: steppers, context: context)
      case .timeBar(let bar): TimeBarView(bar: bar, context: context)
      case .chart(let chart):
        // Axis labels have no room to grow into; the chart is also said in one sentence.
        ChartView(chart: chart, context: context).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      case .field(let id, let value, let prompt, _, let opens):
        FieldView(id: id, value: value, prompt: prompt, opensTyping: opens, context: context)
      case .countdown(let words, let until):
        CountdownView(words: words, until: until, context: context)
      case .undo(let id, let words, let until):
        if context.now.now < until {
          PageButtonView(button: PageButton(id, words, .quiet), context: context)
        }
      case .appNames(let shown, let more, let apps):
        AppNamesView(shown: shown, more: more, apps: apps, context: context)
      case .windows(let id, let choices, let chosen, let showing):
        WindowChoicesView(
          id: id, choices: choices, chosen: chosen, showing: showing, context: context)
      case .friendWindows(let tiles): FriendTilesView(tiles: tiles, context: context)
      case .framed(let windows, let hold):
        FramedView(windows: windows, context: context)
          .modifier(Held(hold: hold, context: context))
      case .preview(let id, let moves): PreviewView(id: id, moves: moves, context: context)
      case .segments(let id, let choices, let chosen):
        SegmentsView(id: id, choices: choices, chosen: chosen, context: context)
      case .button(let button): PageButtonView(button: button, context: context)
      case .pair:
        ButtonStack(
          buttons: part.buttons,
          sideBySide: !Fit.stackPair(
            part.buttons.map(\.label.text), width: context.width, context.text), context: context)
      case .dayBar(let slices, let from, let to):
        DayBarView(slices: slices, from: from, to: to, context: context)
      case .widget(let message, let wide):
        WidgetView(message: message, wide: wide, context: context).cutsAsSeen()
      case .dragToLock: DragWords(part: part, context: context)
      case .timePicker(let id, let name, let value, let limits):
        WheelView(id: id, name: name, value: .time(value, within: limits), context: context)
      case .dayPicker(let id, let name, let value, let from):
        WheelView(id: id, name: name, value: .day(value, from: from), context: context)
      case .listening(let words): ListeningView(words: words, context: context)
      case .progress(let done, let count, let spoken):
        DashesView(done: done, count: count, spoken: spoken, context: context)
      case .steps(let steps): StepsView(steps: steps, context: context)
      case .bullets(let lines): BulletsView(lines: lines, context: context)
      case .shapes(let id, let choices, let chosen):
        ShapesView(id: id, choices: choices, chosen: chosen, context: context)
      case .frameColors(let id, let colors, let chosen):
        FrameColorsView(id: id, colors: colors, chosen: chosen, context: context)
      case .linkPreview(let window, let title, let detail):
        LinkPreviewView(window: window, title: title, detail: detail, context: context)
      case .group(let title, let rows): GroupView(title: title, rows: rows, context: context)
      }
    }
  }

  /// The only filled card: the line about driving.
  struct WarningView: View {
    let words: Phrase
    let detail: Phrase?
    let action: PageButton?
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: 0) {
          Say(words, .button)
          if let detail { Say(detail, .small).under(.button) }
        }
        .accessibilityElement(children: .combine)
        if let action {
          Button {
            context.send(.tap(action.id))
          } label: {
            HStack(spacing: Metrics.Row.between) {
              Say(action.label, .strongName)
              Spacer(minLength: 0)
              Arrow()
            }
            .frame(minHeight: Metrics.tap)
          }
          .buttonStyle(Pressed())
          .disabled(!action.enabled)
        }
      }
      .multilineTextAlignment(.leading)
      .foregroundStyle(Colors.onMainButton.color)
      .padding(.horizontal, Metrics.Block.inside)
      .padding(.top, Metrics.Space.medium)
      // Its action has its own room under its words.
      .padding(.bottom, action == nil ? Metrics.Space.medium : Metrics.Space.tight)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: Metrics.Block.corner, style: .continuous)
          .fill(Colors.warning.color))
    }
  }

  struct DragWords: View {
    let part: Part
    let context: Context
    @Environment(\.pastTheLine) private var past

    var body: some View {
      if case .dragToLock(_, let before, let after) = part {
        Say(past ? after : before, .lead)
      }
    }
  }

  extension EnvironmentValues {
    @Entry var pastTheLine = false
  }
#endif
