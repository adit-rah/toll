import Promises

/// Pages that are built and that no tap, link or notification leads to, each with why. The list only
/// gets shorter: a page on it that can be reached fails the test.
enum NoWayIn {
  static let pages: [String: String] = {
    let why: [String: [String]] = [
      "no part opens the plan's questions yet": [
        "ask-as-far", "ask-fewer-nights", "ask-kept", "ask-leave-open", "ask-sooner",
      ],
      "nothing opens the page that asks about sleepiness by day, or what follows it": [
        "sleepy-by-day", "health-signs", "see-a-doctor", "doctor-notes",
      ],
      "its notification and card open Tonight": ["how-slept"],
      "the row for a nap on \"Today\" can't be tapped": ["nap"],
      "no part hears an invitation's link yet": ["joining"],
      "no page offers to share a window yet": ["shareWindow"],
      "nothing asks what opens once apps lock": ["turned-in"],
      "no part knows that someone has been gone for weeks": ["pick-up"],
      "no card or row shows that something went wrong": ["snag"],
      "no row chooses whom to call ahead of time": ["someone-to-call"],
      "\"No thanks\" to the calendar leads nowhere": ["start-early", "start-early-times"],
      "no part says when weekends run late": ["your-mornings"],
    ]
    return Dictionary(uniqueKeysWithValues: why.flatMap { why, ids in ids.map { ($0, why) } })
  }()
}
