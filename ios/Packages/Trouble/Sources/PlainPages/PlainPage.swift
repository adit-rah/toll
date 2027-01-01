#if canImport(SwiftUI)
  import Pages
  import Promises
  import SwiftUI
  import Words

  /// Draws a page with iPhone's own type and buttons. No font of ours, no picture and no movement: any
  /// of those may be what broke. It's dark, because someone may be in bed.
  public struct PlainPage: View {
    private let app: BareApp
    @Environment(\.scenePhase) private var phase
    /// The least height a thumb finds.
    private static let reach: CGFloat = 44

    public init(_ app: BareApp) { self.app = app }

    public var body: some View {
      ScrollView {
        if let page = app.page {
          VStack(alignment: .leading, spacing: 20) {
            if page.wayOut != nil {
              Button {
                app.goBack()
              } label: {
                Text(SharedWords().back.text).frame(minHeight: Self.reach).contentShape(.rect)
              }
              .foregroundStyle(.white)
            }
            if let title = page.title {
              Text(title.text).font(.title.bold()).accessibilityAddTraits(.isHeader)
            }
            if app.hasLooked { rest(of: page) }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(24)
        }
      }
      .preferredColorScheme(.dark)
      .task(id: phase) {
        guard phase == .active else { return }
        while !Task.isCancelled {
          await app.look()
          try? await Task.sleep(for: .seconds(30))
        }
      }
    }

    @ViewBuilder private func rest(of page: Page) -> some View {
      if let lead = page.lead { words(lead) }
      ForEach(Array(page.parts.enumerated()), id: \.offset) { part($0.element) }
      // White is the one that goes on, and stands at the bottom.
      ForEach(page.others + [page.main].compactMap { $0 }) { button($0) }
      if let print = page.finePrint { words(print) }
    }

    /// Only what a page in trouble is made of. Anything else is left out.
    @ViewBuilder private func part(_ part: Part) -> some View {
      switch part {
      case .words(let phrase), .note(let phrase), .factLine(let phrase), .heading(let phrase):
        words(phrase)
      case .button(let one): button(one)
      case .rows(let rows):
        ForEach(rows) { row in
          VStack(alignment: .leading, spacing: 4) {
            Text(row.name.text).font(.headline)
            if let detail = row.detail { Text(detail.text) }
          }
          .accessibilityElement(children: .combine)
        }
      default: EmptyView()
      }
    }

    private func words(_ phrase: Phrase) -> some View {
      Text(phrase.text).accessibilityLabel(phrase.voice).fixedSize(
        horizontal: false, vertical: true)
    }

    @ViewBuilder private func button(_ one: PageButton) -> some View {
      let press = Button {
        Task { await app.tap(one.id) }
      } label: {
        // The words keep their place while the button is at work.
        Text(one.label.text)
          .frame(maxWidth: .infinity, minHeight: one.kind == .words ? Self.reach : nil)
          .contentShape(.rect)
          .opacity(app.busy.contains(one.id) ? 0 : 1)
          .overlay {
            if app.busy.contains(one.id) {
              ProgressView().tint(one.kind == .main ? .black : .white)
            }
          }
      }
      .accessibilityLabel(one.label.voice).controlSize(.large).disabled(!one.enabled)
      switch one.kind {
      // Black on white and white on dark gray, so that neither reads as switched off.
      case .main: press.buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black)
      case .words: press.buttonStyle(.plain).font(.body.weight(.semibold))
      case .quiet, .delete: press.buttonStyle(.bordered).tint(.gray).foregroundStyle(.white)
      }
    }
  }
#endif
