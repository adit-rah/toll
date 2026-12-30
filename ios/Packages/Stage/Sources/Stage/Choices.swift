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
      let mark = Fit.mark(many: many, chosen: picked)
      // A tick stands beside the words at every size; alone above them it reads as its own line.
      let large = context.text.isAccessibility
      let above = large && mark != .tick
      let layout =
        above
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
        : AnyLayout(HStackLayout(alignment: large ? .firstTextBaseline : .center, spacing: 12))
      return Button {
        context.send(.choose(id, choice.id))
      } label: {
        // The arrow stays beside the words at every size, halfway down, as on a row.
        HStack(spacing: 12) {
          layout {
            if let mark, above || mark != .tick { MarkView(mark: mark, context: context) }
            VStack(alignment: .leading, spacing: 2) {
              Say(choice.name, context.night ? .lockedChoice : .name)
              if let detail = choice.detail {
                Say(detail, context.night ? .lockedChoiceDetail : .small)
                  .foregroundStyle(context.secondInk)
              }
            }
            if !above { Spacer(minLength: 0) }
            if mark == .tick { MarkView(mark: .tick, context: context) }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          if context.light.choicesOpen(chosen: chosen, many: many, on: context.layout) {
            Image(systemName: "chevron.right").imageScale(.small).fontWeight(.semibold)
              .accessibilityHidden(true)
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

  struct MarkView: View {
    let mark: ChoiceMark
    let context: Context

    var body: some View {
      switch mark {
      case .box(let on): Checkbox(on: on, context: context)
      case .tick:
        Image(systemName: "checkmark").fontWeight(.bold).accessibilityHidden(true)
      }
    }
  }

  struct Checkbox: View {
    let on: Bool
    let context: Context
    /// Grows with the words, so its tick still fits in it at the largest sizes.
    @ScaledMetric(relativeTo: .body) private var side = 22.0

    var body: some View {
      RoundedRectangle(cornerRadius: 6, style: .continuous)
        .strokeBorder(context.ink, lineWidth: 2)
        .background(
          RoundedRectangle(cornerRadius: 6, style: .continuous).fill(on ? context.ink : .clear)
        )
        .overlay {
          if on {
            Image(systemName: "checkmark").font(.system(size: Fit.tick(in: side), weight: .bold))
              .foregroundStyle(context.behind)
          }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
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
          Image(systemName: "chevron.right").imageScale(.small).fontWeight(.semibold)
            .accessibilityHidden(true)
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
              // An outline and heavier words. A white fill is the page's one button.
              .background {
                if picked {
                  Outline(color: context.ink, width: Metrics.Card.chosenLine, corner: 10)
                }
              }
          }
          .buttonStyle(Pressed())
          .accessibilityAddTraits(picked ? .isSelected : [])
          .cutsAsSeen()
        }
      }
      .padding(3)
      .background(Outline(color: context.palette.cardLine.color, corner: 13))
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
