import Promises

/// Pages that are built and that no tap, link or notification leads to, each with why. The list only
/// gets shorter: a page on it that can be reached fails the test.
enum NoWayIn {
  static let pages: [String: String] = {
    let why: [String: [String]] = [
      "no part opens the plan's questions yet": ["ask-as-far", "ask-kept"],
      "nothing says which nights ran late, or what to lock instead": ["ask-fewer-nights"],
      "the lock doesn't note which app an unlock was for": ["ask-leave-open"],
      "no part hears an invitation's link yet": ["joining"],
      "no page offers to share a window yet": ["shareWindow"],
      "nothing asks what opens once apps lock": ["turned-in"],
      "no row chooses whom to call ahead of time": ["someone-to-call"],
      "no part says when weekends run late": ["your-mornings"],
    ]
    return Dictionary(uniqueKeysWithValues: why.flatMap { why, ids in ids.map { ($0, why) } })
  }()
}
