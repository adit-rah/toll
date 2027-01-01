#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// One thing in a page's column. It has no room of its own over or under it but what `Block.empty`
  /// says.
  struct BlockView: View {
    let block: Block
    let context: Context
    let leave: () -> Void

    var body: some View {
      switch block {
      case .title(let title, let corner): TitleLine(title: title, corner: corner, context: context)
      case .lead(let words): Say(words, context.light.lead).evenLines(context.text)
      case .fine(let words): Say(words, .small).foregroundStyle(context.secondInk)
      case .leave(let words):
        Button(action: leave) {
          Say(words, .small)
            .foregroundStyle(context.secondInk)
            .frame(maxWidth: .infinity, minHeight: Metrics.tap, alignment: .leading)
        }
        .buttonStyle(Pressed())
      case .window(let picture):
        context.window(picture, false, [], [])
          .frame(height: StageNumbers.windowAmongWords)
          .clipShape(RoundedRectangle(cornerRadius: Metrics.Corner.picture, style: .continuous))
          .accessibilityHidden(true)
      case .part(let part):
        PartView(part: part, context: context).keepsDrags(part.keepsDrags)
          .endsOne(part.isUsed && context.text.isAccessibility)
      }
    }
  }

  /// The title, and the page's small button at the end of its line. Large words give the button a line
  /// of its own.
  private struct TitleLine: View {
    let title: Phrase?
    let corner: PageButton?
    let context: Context

    var body: some View {
      let layout =
        context.text.isAccessibility
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Metrics.Space.close))
        : AnyLayout(HStackLayout(alignment: .center, spacing: Metrics.Space.near))
      layout {
        if let title {
          Say(title, .title)
            .evenLines(context.text)
            .accessibilityAddTraits(.isHeader)
            .accessibilitySortPriority(2)
        }
        if let corner {
          if !context.text.isAccessibility { Spacer(minLength: 0) }
          // It adds no height to the line.
          PageButtonView(button: corner, context: context, flush: true)
            .fixedSize()
            .frame(height: context.text.isAccessibility ? nil : TypeStyle.title.lineHeight)
        }
      }
    }
  }
#endif
