import Foundation
import Promises

@testable import Evening

extension Made {
  static var evening: EveningKept {
    var kept = EveningKept()
    kept.tonight = .init(night: night, added: 10, ended: date)
    kept.answered = night
    kept.spent = [.init(night: night, well: true)]
    kept.evenings = [.init(night: night, from: date, to: date, ended: date)]
    kept.neverAsk = true
    kept.outside = date
    var task = TomorrowsTask(
      id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!, text: "Post the form",
      night: night)
    task.time = TimeOfDay(9, 30)
    task.done = true
    kept.tasks = [task]
    kept.reminders = [task.id: "reminder"]
    return kept
  }
}
