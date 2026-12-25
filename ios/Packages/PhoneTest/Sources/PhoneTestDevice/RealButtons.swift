#if os(iOS)
  import PhoneTest
  import PhoneTestSharedDevice
  import Promises
  import SwiftUI

  /// The buttons of the questions asked of the app's own lock.
  struct RealButtons: View {
    let question: Question
    let model: TestModel
    @State private var now = ""
    @State private var isAsking = false
    @State private var number = ""
    @Environment(\.openURL) private var openURL

    var body: some View {
      Group {
        if question != .widget && question != .carried { Text(now) }
        switch question {
        case .carried:
          Button("Show what came over") { run { await RealTests.carried($0) } }
          answers("Are the lock and unlock times the same?", "carried.answer", "times")
          answers("Are the same apps chosen, and as many?", "carried.answer", "apps")
        case .clocksBack:
          Button("It’s urgent") { run { await RealTests.urgent($0) } }
          if let night = Self.clocksGoBack() {
            Text("Set the date to \(night.formatted(date: .long, time: .omitted)), 12:48 am.")
          } else {
            Text("Your time zone never moves its clocks, so this one can't be tried.")
          }
          Button("Start watching") { model.note("clocksBack.begin") }
        case .reinstall:
          Button("It’s urgent") { run { await RealTests.urgent($0) } }
          send("Lock now", .lockNow(from: .app))
          Button("Look") { run { _ in await RealTests.look() } }
        case .clockMoves, .timerList, .wakesAfter, .accessOff: EmptyView()
        case .reach:
          Button("It’s urgent") { run { await RealTests.urgent($0) } }
          send("Lock now", .lockNow(from: .app))
          send("End the lock I started", .endEarlyLock)
          ReachAnswers(model: model)
          TextField("Your own number", text: $number).keyboardType(.phonePad)
          Text("With the lock on and Phone shut:")
          link("Call this number", "tel:")
          answers("Did the call start?", "reach.answer", "call")
          Text("With the lock on and Messages shut:")
          link("Text this number", "sms:")
          answers("Could you send the text?", "reach.answer", "text")
        case .urgent:
          send("Lock now", .lockNow(from: .app))
          send("I need 5 minutes", .unlock(.fiveMinutes))
          Button("It’s urgent") { run { await RealTests.urgent($0) } }
          send("Lock again", .lockAgain)
          Button("A chosen app stayed blocked") { model.note("urgent.blocked") }
          send("End the lock I started", .endEarlyLock)
        case .ontime:
          Button("Start counting") { model.note("ontime.begin") }
          answers("Was a chosen app blocked after lock time?", "ontime.answer", "blocked")
          answers("Did it open after unlock time?", "ontime.answer", "opened")
        case .erase:
          send("Lock now", .lockNow(from: .app))
          Button("Delete everything", role: .destructive) { isAsking = true }
            .confirmationDialog(
              "Delete everything the app knows? Your test results go too.",
              isPresented: $isAsking, titleVisibility: .visible
            ) {
              Button("Delete everything", role: .destructive) { run { await RealTests.erase($0) } }
            }
          answers("Did a chosen app open?", "erase.answer", "opened")
          Text("Answer “No” here after your next lock time, if nothing locked then.")
          answers("Did anything lock?", "erase.answer", "lockedLater")
        case .widget:
          Button("A tap did nothing") { model.note("widget.nothing") }
          Button("A tap was slower than 2 seconds") { model.note("widget.slow") }
        default: EmptyView()
        }
      }
      .task { await look() }
    }

    private func link(_ title: String, _ scheme: String) -> some View {
      Button(title) {
        if let own = Reach.ownNumber(number), let url = URL(string: scheme + own) { openURL(url) }
      }
      .disabled(Reach.ownNumber(number) == nil)
    }

    /// The next night the clocks go back where this iPhone is.
    private static func clocksGoBack() -> Date? {
      let zone = TimeZone.current
      var date = Date()
      for _ in 0..<4 {
        guard let next = zone.nextDaylightSavingTimeTransition(after: date) else { return nil }
        if zone.secondsFromGMT(for: next) < zone.secondsFromGMT(for: next - 1) { return next }
        date = next
      }
      return nil
    }

    private func send(_ title: String, _ command: LockCommand) -> some View {
      Button(title) { run { await RealTests.send(command, to: $0) } }
    }

    @ViewBuilder private func answers(_ asked: String, _ kind: String, _ key: String)
      -> some View
    {
      Text(asked)
      Button("Yes") { model.note(kind, ["asked": key, "yes": "1"]) }
      Button("No") { model.note(kind, ["asked": key, "yes": "0"]) }
    }

    private func run(_ work: @escaping @Sendable (RealParts) async -> String) {
      guard let parts = model.real else {
        model.said = "This build has no lock to ask."
        return
      }
      Task {
        model.said = await work(parts)
        model.reload()
        await look()
      }
    }

    private func look() async {
      guard let parts = model.real else { return }
      await RealTests.noteNights(parts)
      now = await RealTests.words(parts)
      model.reload()
    }
  }

  private struct ReachAnswers: View {
    let model: TestModel

    var body: some View {
      ForEach(Reach.ways, id: \.key) { way in
        Text(way.title)
        ForEach(Reach.apps, id: \.self) { app in
          HStack {
            Text(app)
            Spacer()
            answer("Yes", "1", Reach.key(way.key, app))
            answer("No", "0", Reach.key(way.key, app))
          }
        }
      }
    }

    private func answer(_ title: String, _ yes: String, _ asked: String) -> some View {
      Button(title) { model.note("reach.answer", ["asked": asked, "yes": yes]) }
        .buttonStyle(.bordered)
        .accessibilityLabel("\(title), \(asked.replacingOccurrences(of: "-", with: " "))")
    }
  }
#endif
