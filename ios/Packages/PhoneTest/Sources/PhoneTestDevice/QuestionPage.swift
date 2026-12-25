#if os(iOS)
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI

  struct QuestionPage: View {
    let question: Question
    let model: TestModel

    var body: some View {
      List {
        Section {
          Text(question.whatToDo)
          ForEach(missing, id: \.self) { Text("This build has no \($0.name), so this can't run.") }
        }
        if question.locks && question != .memory { AppChoice(model: model) }
        Section {
          switch question {
          case .setup: EmptyView()
          case .alarms, .note, .link, .health, .daylight, .place:
            OpenButtons(question: question, model: model)
          case .widget, .refresh, .five, .update, .app, .delete, .calls, .memory:
            LockButtons(question: question, model: model)
          }
          if !model.said.isEmpty { Text(model.said) }
        } footer: {
          if question.locks {
            Text(
              "A lock ends by itself within 15 minutes. One case isn't certain: if the iPhone is off "
                + "when it should end, an app may still be locked afterwards. Tap the button on its "
                + "lock screen, or open this app.")
          }
        }
        Section("So far") {
          Text(model.verdict(question).result.rawValue)
          Text(model.verdict(question).seen)
        }
      }
      .navigationTitle(question.title)
      .navigationBarTitleDisplayMode(.inline)
      .onAppear { model.said = "" }
    }

    private var missing: [ExtensionKind] {
      question.needsExtensions.filter { !model.extensions.contains($0) }
    }
  }
#endif
