import Foundation
import Promises
import Words

/// Siri, Control Center, the Action button, a Watch, Sleep Focus and plugging in. Each sends the
/// lock's one command, and says only what the lock then says.
public enum OtherWays {
  public static func command(from doorway: Doorway) -> AppCommand {
    .lock(.lockNow(from: doorway))
  }

  /// What's said back. "Locked" only when the lock says so. Otherwise it's what a widget would say
  /// now, and nil when the lock couldn't be asked: then the app is opened and nothing is claimed.
  public static func reply(
    to done: Tapper.Done, at now: Date, in calendar: Calendar, day: WidgetDay?,
    _ messages: any MessagePart, _ words: WidgetWords
  ) -> String? {
    guard let status = done.status else { return nil }
    if status.isLocked, let span = status.span {
      let parts = calendar.dateComponents([.hour, .minute], from: span.unlock)
      let time = TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      return words.appsAreLocked(status.apps, until: time).text
    }
    let answer = WidgetAnswer(
      status, from: now, trueUntil: now.addingTimeInterval(1), zone: calendar.timeZone.identifier)
    let card = WidgetRule.card(
      at: now, in: calendar, WidgetInputs(answer: answer, day: day), messages, size: .small)
    return card.voice.isEmpty ? nil : card.voice
  }
}
