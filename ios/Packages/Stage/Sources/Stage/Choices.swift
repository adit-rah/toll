#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// Answers. Where one is chosen each is a block, which does it at once. Where there may be several
  /// each is a row to tick.
  struct ChoicesView: View {
    let id: String
    let choices: [Choice]
    let chosen: Set<String>
    let many: Bool
    let context: Context

    var body: some View {
      VStack(spacing: many ? 0 : Gap.blocks.rawValue) {
        ForEach(Array(choices.enumerated()), id: \.element.id) { index, choice in
          let picked = chosen.contains(choice.id)
          Button {
            context.send(.choose(id, choice.id))
          } label: {
            if many {
              toTick(choice, picked).lineOver(index, context)
            } else {
              block(choice, picked)
            }
          }
          .buttonStyle(Pressed())
          // A label on the button itself: an element around it would be read a second time.
          .accessibilityLabel(Reading.choice(choice, chosen: picked).label)
          .accessibilityAddTraits(picked ? .isSelected : [])
        }
      }
    }

    private func look(_ choice: Choice) -> RowLook {
      RowLook(choice, many: many, night: context.night, context.text)
    }

    private func block(_ choice: Choice, _ picked: Bool) -> some View {
      let look = look(choice)
      return TwoLines(name: choice.name, detail: choice.detail, look: look.lines, context: context)
        .padding(.top, look.above)
        .padding(.bottom, look.below)
        .padding(.horizontal, Metrics.Block.inside)
        .frame(maxWidth: .infinity, minHeight: look.height, alignment: .leading)
        .blockFill(context)
        .ringed(picked, context, corner: Metrics.Block.corner)
    }

    private func toTick(_ choice: Choice, _ picked: Bool) -> some View {
      let look = look(choice)
      let light = context.night ? look.lines.name : TypeStyle.body
      return HStack(spacing: Metrics.Tick.beside) {
        Tick(on: picked, context: context)
        VStack(alignment: .leading, spacing: 0) {
          NameToChoose(
            name: choice.name, chosen: picked, light: light, heavy: look.lines.name,
            alignment: .leading
          )
          // The lighter one's line is the taller, and the row is as tall as the heavier one's.
          .padding(.vertical, (look.lines.name.lineHeight - light.lineHeight) / 2)
          if let detail = choice.detail {
            Say(detail, look.lines.detail).under(look.lines.name, by: look.lines.gap)
              .foregroundStyle(context.secondInk)
          }
        }
        // The room is the words', or one line beside its box would be a taller row than the rest.
        .padding(.top, look.above)
        .padding(.bottom, look.below)
      }
      .multilineTextAlignment(.leading)
      .frame(maxWidth: .infinity, minHeight: look.height, alignment: .leading)
    }
  }

  extension View {
    /// The one quiet fill, of what does something at once.
    func blockFill(_ context: Context, corner: Double = Metrics.Block.corner) -> some View {
      background {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
          .fill(context.palette.block.color)
      }
    }
  }

  /// Until its page says what it is: a row that opens something, or words to read.
  struct CardView: View {
    let card: Card
    let buttons: [PageButton]
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        if let row = card.row {
          RowsView(rows: [row], context: context)
        } else {
          VStack(alignment: .leading, spacing: 0) {
            if let label = card.label {
              Say(label, .small).foregroundStyle(context.secondInk)
              Say(card.title, .heading).under(.small, by: .blocks)
            } else {
              Say(card.title, .heading)
            }
            if let detail = card.detail { Say(detail, .lead).under(.heading, by: .blocks) }
          }
          .multilineTextAlignment(.leading)
          .frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityElement(children: .combine)
        }
        if card.apps > 0 {
          AppIcons(shown: card.apps, apps: card.appsOf, large: true, context: context)
            .padding(.top, card.row == nil ? Gap.words.rawValue : 0)
        }
        if !buttons.isEmpty {
          let stacked = Fit.stackPair(buttons.map(\.label.text), width: context.width, context.text)
          ButtonStack(buttons: buttons, sideBySide: !stacked, context: context)
            .padding(.top, card.row == nil ? Gap.words.rawValue : 0)
        }
      }
    }
  }

  /// One of a few. The chosen one has a block of its own on theirs, and heavier words.
  struct SegmentsView: View {
    let id: String
    let choices: [Choice]
    let chosen: String
    let context: Context

    var body: some View {
      let stacked = Fit.stackSegments(choices.map(\.name.text), width: context.width, context.text)
      let layout =
        stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
      layout {
        ForEach(choices) { choice in
          let picked = choice.id == chosen
          Button {
            context.send(.choose(id, choice.id))
          } label: {
            NameToChoose(name: choice.name, chosen: picked)
              .padding(.horizontal, Metrics.Segments.words)
              .frame(maxWidth: .infinity, minHeight: Metrics.tap)
              .background {
                RoundedRectangle(cornerRadius: Metrics.Corner.small, style: .continuous)
                  .fill(context.palette.block.color)
                  .shows(picked)
              }
          }
          .buttonStyle(Pressed())
          .accessibilityAddTraits(picked ? .isSelected : [])
        }
      }
      .padding(Metrics.Segments.inside)
      .blockFill(context, corner: Metrics.Corner.small + Metrics.Segments.inside)
    }
  }

  /// It keeps its own text, as iPhone's fields do, and tells the page. Letters that went to the page and
  /// came back were written over words iPhone had just completed.
  struct FieldView: View {
    let id: String
    let value: String
    let prompt: Phrase
    /// The keyboard comes by itself, right after the page. The first one takes iPhone up to a second to
    /// make, and the page mustn't wait for it.
    let opensTyping: Bool
    let context: Context
    @State private var text: String
    @FocusState private var typing: Bool

    init(id: String, value: String, prompt: Phrase, opensTyping: Bool, context: Context) {
      (self.id, self.value, self.prompt) = (id, value, prompt)
      (self.opensTyping, self.context) = (opensTyping, context)
      _text = State(initialValue: value)
    }

    var body: some View {
      TextField(
        prompt.text, text: $text, prompt: Text(prompt.text).foregroundStyle(context.secondInk),
        axis: .vertical
      )
      .focused($typing)
      .preference(key: Writing.self, value: typing)
      .task {
        guard opensTyping else { return }
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if !Task.isCancelled { typing = true }
      }
      .onChange(of: text) { context.send(.type(id, text)) }
      // A page may keep less than was typed. It's seen once the typing rests.
      .task(id: [text, value]) {
        try? await Task.sleep(for: .seconds(StageNumbers.settles))
        if !Task.isCancelled, text != value { text = value }
      }
      .typeStyle(.body)
      .tint(context.ink)
      .lineLimit(3...12)
      .padding(Metrics.Block.inside)
      .blockFill(context)
      .accessibilityLabel(prompt.voice)
    }
  }
#endif
