#if canImport(SwiftUI)
  import Look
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
            VStack(alignment: .leading, spacing: 2) {
              Say(choice.name, context.night ? .lockedChoice : .name)
              if let detail = choice.detail {
                Say(detail, context.night ? .lockedChoiceDetail : .small)
                  .foregroundStyle(context.secondInk)
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          // One place for both, so the words have the same room before and after.
          if !many {
            ZStack {
              Arrow().opacity(opens ? 1 : 0)
              Tick(on: picked)
            }
          }
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, Metrics.Card.inside)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: height(choice), alignment: .leading)
        .background(
          Outline(
            color: (picked ? context.palette.chosenLine : context.palette.cardLine).color,
            width: picked ? Metrics.Card.chosenLine : Metrics.Card.line))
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
      VStack(alignment: .leading, spacing: 12) {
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
            buttons.map(\.label.text), width: context.width - 32, context.text)
          ButtonStack(buttons: buttons, sideBySide: !stacked, context: context, inCard: true)
        }
      }
      .padding(Metrics.Card.inside)
      .background(Outline(color: context.palette.cardLine.color))
    }

    private var words: some View {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 2) {
          if let label = card.label {
            HStack(spacing: 8) {
              if card.locked { Image(systemName: "lock.fill").accessibilityHidden(true) }
              Say(label, .name)
            }
          }
          Say(card.title, card.isOneLine ? .name : card.locked ? .number : .heading)
          if let detail = card.detail {
            Say(detail, .small).foregroundStyle(context.secondInk)
          }
          if card.apps > 0 {
            AppIcons(shown: card.apps, apps: card.appsOf, context: context).padding(.top, 8)
          }
        }
        Spacer(minLength: 0)
        if card.showsArrow {
          Arrow()
        }
      }
      .multilineTextAlignment(.leading)
      .frame(maxWidth: .infinity, minHeight: card.isOneLine ? 24 : nil, alignment: .leading)
      .contentShape(Rectangle())
    }
  }

  struct SegmentsView: View {
    let id: String
    let choices: [Choice]
    let chosen: String
    let context: Context
    @Namespace private var places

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
            Say(choice.name, picked ? .name : .body)
              .padding(.horizontal, 8)
              .frame(maxWidth: .infinity, minHeight: Metrics.tap)
          }
          .buttonStyle(Pressed())
          .matchedGeometryEffect(id: choice.id, in: places)
          .accessibilityAddTraits(picked ? .isSelected : [])
          .cutsAsSeen()
        }
      }
      // An outline and heavier words. A white fill is the page's one button.
      .background {
        Outline(color: context.ink, width: Metrics.Card.chosenLine, corner: Metrics.Segments.corner)
          .matchedGeometryEffect(id: chosen, in: places, isSource: false)
          .opacity(choices.contains { $0.id == chosen } ? 1 : 0)
          .fades(chosen, context)
      }
      .padding(Metrics.Segments.inside)
      .background(
        Outline(
          color: context.palette.cardLine.color,
          corner: Metrics.Segments.corner + Metrics.Segments.inside))
    }
  }

  struct FieldView: View {
    let id: String
    let value: String
    let prompt: Phrase
    /// The keyboard is up as the page opens.
    var opensTyping = false
    let context: Context
    @FocusState private var typing: Bool

    var body: some View {
      TextField(
        prompt.text,
        text: Binding(get: { value }, set: { context.send(.type(id, $0)) }),
        prompt: Text(prompt.text).foregroundStyle(context.secondInk),
        axis: .vertical
      )
      .focused($typing)
      .onAppear { if opensTyping { typing = true } }
      .typeStyle(.body)
      .tint(context.ink)
      .lineLimit(3...12)
      .padding(Metrics.Card.inside)
      .background(Outline(color: context.palette.cardLine.color))
      .accessibilityLabel(prompt.voice)
    }
  }
#endif
