import Words

/// The one sentence that's said outside a page: by iPhone's alarm, once the 10 minutes are over.
public enum TimerWords {
  public static func isUp(_ name: AppName) -> String { DayWords(name: name).tenAreUp.text }
}
