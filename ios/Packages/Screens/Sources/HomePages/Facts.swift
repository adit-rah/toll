import Promises

/// What the app puts in a snapshot for these pages. Neither is saved.
extension FactKey where Value == LockAnswer.Refusal {
  /// Why the lock said no to the last tap. It ends a minute or so later.
  public static var lockRefused: Self { .init("lock.refused") }
}

extension FactKey where Value == Message {
  /// The one question waiting on the home screen.
  public static var homeQuestion: Self { .init("home.question") }
}

/// The messages' names for these, so home and the widget go by the same facts.
extension FactKey where Value == Bool {
  static var beenOutside: Self { .init("outside.today") }
}

extension FactKey where Value == TimeOfDay {
  static var firstStartTomorrow: Self { .init("tomorrow.firstStart") }
}
