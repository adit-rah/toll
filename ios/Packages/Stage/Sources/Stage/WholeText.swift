#if canImport(SwiftUI)
  import Look
  import StageRules
  import SwiftUI
  import os

  /// Words that may be wider than their place, drawn the first way whose widest piece fits: held
  /// together at the person's size, then breaking as usual, then the same a size down. iPhone draws
  /// that one alone. The widths come from the font, so nothing else has to be laid out to know them.
  struct WholeText: View {
    let words: String
    let style: TypeStyle
    let tabular: Bool
    let size: DynamicTypeSize

    var body: some View {
      let _ = Why.watch
      let held = WholeWords.held(words)
      let ways = held == words ? [words] : [held, words]
      ViewThatFits(in: .horizontal) {
        ForEach(WholeWords.sizes(TextSize(size)), id: \.self) { step in
          // Known by its place, so a new time changes the words there and isn't another view.
          ForEach(ways.indices, id: \.self) { way in
            Text(ways[way])
              .typeStyle(style, tabular: tabular)
              .fixedSize(horizontal: false, vertical: true)
              .ideallyAsWide(as: WholeWords.pieces(ways[way]), style, tabular: tabular)
              .dynamicTypeSize(DynamicTypeSize(step))
          }
        }
      }
      // Whoever asks for no width at all gets the words on one line.
      .ideallyAsWide(as: WholeWords.lines(words), style, tabular: tabular)
    }
  }

  /// Tries only: the app's own last steps, in its own log.
  private enum Why {
    static let log = Logger(subsystem: "com.advan.toll", category: "why")
    static let watch: Void = {
      let size = 1 << 18
      var stack = stack_t(ss_sp: malloc(size), ss_size: size, ss_flags: 0)
      sigaltstack(&stack, nil)
      NSSetUncaughtExceptionHandler { why in
        log.error("why \(why.name.rawValue, privacy: .public) \(why.reason ?? "", privacy: .public)")
      }
      for number in [SIGTRAP, SIGABRT, SIGSEGV, SIGBUS, SIGILL] {
        var action = sigaction()
        action.__sigaction_u.__sa_handler = { number in
          Why.log.error("why signal \(number, privacy: .public)")
          for line in Thread.callStackSymbols.prefix(40) {
            Why.log.error("why \(line, privacy: .public)")
          }
          usleep(500_000)
          signal(number, SIG_DFL)
          raise(number)
        }
        action.sa_flags = SA_ONSTACK
        sigaction(number, &action, nil)
      }
    }()
  }
#endif
