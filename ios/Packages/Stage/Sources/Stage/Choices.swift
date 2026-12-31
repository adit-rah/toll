#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  struct ChoicesView: View {
    let id: String
    let choices: [Choice]
    let chosen: Set<String>
    let many: Bool
    let context: Context

    var body: some View {
      VStack(spacing: Metrics.Gap.choices) {
        ForEach(choices) { one($0) }
      }
    }

    private func height(_ choice: Choice) -> Double {
      if context.night {
        return choice.detail == nil ? Metrics.HalfAsleep.button : Metrics.HalfAsleep.choice
      }
      return choice.detail == nil ? Metrics.Button.height : Metrics.Row.twoLines
    }

    private func one(_ choice: Choice) -> some View {
      let picked = chosen.contains(choice.id)
      let opens = context.light.choicesOpen(chosen: chosen, many: many, on: context.layout)
      let large = context.text.isAccessibility
      // Large words leave no room beside them for a box, so it goes above.
      let layout =
        large
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Metrics.Gap.choices))
        : AnyLayout(HStackLayout(spacing: Metrics.Row.between))
      return Button {
        context.send(.choose(id, choice.id))
      } label: {
        HStack(spacing: Metrics.Row.between) {
          layout {
            if many { Tick(on: picked, holder: .square) }
            VStack(alignment: .leading, spacing: Metrics.Space.hair) {
              Say(choice.name, context.night ? .lockedChoice : .name)
              if let detail = choice.detail {
                Say(detail, context.night ? .lockedChoiceDetail : .small)
                  .foregroundStyle(context.secondInk)
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          // One place for both, so the words have the same room before and after. Where there's an arrow
          // it's no wider than that: on a small iPhone the largest "It's urgent" needs the points.
          if context.light.choicesOpen(chosen: [], many: many, on: context.layout) {
            Arrow().shows(opens).overlay(alignment: .trailing) { Tick(on: picked).fixedSize() }
          } else if !many {
            Tick(on: picked)
          }
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, Metrics.Card.inside)
        .padding(.vertical, Metrics.Space.near)
        .frame(maxWidth: .infinity, minHeight: height(choice), alignment: .leading)
        .outlined(chosen: picked, context)
      }
      .buttonStyle(Pressed())
      // A label on the button itself: an element around it would be read a second time.
      .accessibilityLabel(Reading.choice(choice, chosen: picked).label)
      .accessibilityAddTraits(picked ? .isSelected : [])
      .cutsAsSeen()
    }
  }

  struct CardView: View {
    let card: Card
    let buttons: [PageButton]
    let context: Context

    var body: some View {
      VStack(alignment: .leading, spacing: Metrics.Gap.aThingAndItsWords) {
        if let opens = card.opens {
          Button {
            context.send(.tap(opens))
          } label: {
            // The room inside the outline is part of the button too.
            words.padding(Metrics.Card.inside).contentShape(Rectangle())
          }
          .buttonStyle(Pressed())
          .padding(-Metrics.Card.inside)
        } else {
          words.accessibilityElement(children: .combine)
        }
        if !buttons.isEmpty {
          let stacked = Fit.stackPair(
            buttons.map(\.label.text), width: context.width - Metrics.Card.inside * 2, context.text)
          ButtonStack(buttons: buttons, sideBySide: !stacked, context: context, inCard: true)
        }
      }
      .padding(Metrics.Card.inside)
      .background(Outline(color: context.palette.outline.color))
    }

    private var words: some View {
      HStack(spacing: Metrics.Row.between) {
        VStack(alignment: .leading, spacing: Metrics.Space.hair) {
          if let label = card.label {
            HStack(spacing: Metrics.Space.close) {
              if card.locked { Padlock() }
              Say(label, .name)
            }
          }
          Say(card.title, card.isOneLine ? .name : card.locked ? .cardNumber : .heading)
          if let detail = card.detail {
            Say(detail, .small).foregroundStyle(context.secondInk)
          }
          if card.apps > 0 {
            AppIcons(shown: card.apps, apps: card.appsOf, context: context).padding(
              .top, Metrics.Space.close)
          }
        }
        Spacer(minLength: 0)
        if card.showsArrow {
          Arrow()
        }
      }
      .multilineTextAlignment(.leading)
      .frame(
        maxWidth: .infinity, minHeight: card.isOneLine ? TypeStyle.name.lineHeight : nil,
        alignment: .leading
      )
      .contentShape(Rectangle())
    }
  }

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
              // An outline and heavier words. A white fill is the page's one button.
              .outlined(chosen: picked, context, corner: Metrics.Corner.small, line: .clear)
          }
          .buttonStyle(Pressed())
          .accessibilityAddTraits(picked ? .isSelected : [])
          .cutsAsSeen()
        }
      }
      .padding(Metrics.Segments.inside)
      .background(
        Outline(
          color: context.palette.outline.color,
          corner: Metrics.Corner.small + Metrics.Segments.inside))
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
      .padding(Metrics.Card.inside)
      .background(Outline(color: context.palette.outline.color))
      .accessibilityLabel(prompt.voice)
    }
  }
#endif
