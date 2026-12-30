#if os(macOS)
  import AppKit
  import Promises
  import SwiftUI
  import Testing

  @testable import Stage

  @MainActor @Suite struct WholeTextTests {
    private func size(_ words: String, room: Double?) -> CGSize {
      let say = Say(Phrase(words), .title, tabular: true)
        .environment(\.dynamicTypeSize, .accessibility5)
      let host = NSHostingView(
        rootView: Group { if let room { say.frame(width: room) } else { say.fixedSize() } })
      host.layoutSubtreeIfNeeded()
      return host.fittingSize
    }

    @Test func aTimeIsOnOneLineAndAWordIsWhole() {
      let line = size("11:10\u{a0}pm", room: nil)
      #expect(size("11:10\u{a0}pm", room: line.width + 2).height == line.height)
      let two = size("Notifications tonight", room: nil)
      #expect(two.height == line.height && two.width > line.width)
      #expect(size("Notifications tonight", room: two.width * 0.7).height > line.height)
    }
  }
#endif
