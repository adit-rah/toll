import Pages
import Promises
import Words

/// "Choose a time" for a line.
enum ChangeTime {
  /// A line with no time starts the wheel at the wake-up.
  static func shown(_ line: PlanLine, _ now: Snapshot) -> TimeOfDay? {
    line.time ?? now.plan?.line(.unlock)?.time
  }

  static func page(
    _ kind: PlanLineKind, _ state: YourPlan.State, _ now: Snapshot, _ words: PlanPageWords
  ) -> Page {
    let name = now.name(of: kind, words)
    guard !now.lock.isNight, let line = now.plan?.line(kind),
      let time = state.picked ?? shown(line, now)
    else {
      return Page(.change(kind), .view, wayOut: .back, title: name)
    }
    return Page(
      .change(kind), .view, wayOut: .back, title: name,
      parts: [.timePicker(id: "time", name: name, value: time)],
      main: PageButton("save", words.shared.save, .main))
  }
}
