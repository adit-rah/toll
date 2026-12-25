import Look
import SwiftUI
import Words

/// `new-type`: two lines of each tight style, so a render shows the line heights as drawn.
struct TypeSample: View {
  private let words = SharedWords()

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Metrics.Gap.betweenGroups) {
        Text("\(Format.time(.init(23, 10)))\n\(Format.time(.init(7, 0)))")
          .typeStyle(.hero).accessibilityIdentifier("hero")
        Text("\(words.appsLockedUntil.text)\n\(words.writeTomorrowsTasks.text)")
          .typeStyle(.title).accessibilityIdentifier("title")
        Text("\(words.callsStillWork.text)").typeStyle(.body).accessibilityIdentifier("body")
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(Metrics.margin)
    }
    .foregroundStyle(Colors.text.color)
    .background(Colors.listPage.color)
    .onAppear { LookFonts.register() }
  }
}
