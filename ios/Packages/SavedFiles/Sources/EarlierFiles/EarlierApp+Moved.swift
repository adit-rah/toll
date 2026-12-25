extension EarlierApp {
  /// As it is on another iPhone. Chosen apps mean nothing there and no lock runs, so the apps have to
  /// be chosen again. The times, rules and places stay.
  public func forgettingThePhone() -> EarlierApp {
    func forgetting(_ chosen: Chosen) -> Chosen {
      var chosen = chosen
      chosen.apps = Apps()
      chosen.daytimeApps = [:]
      return chosen
    }
    return EarlierApp(
      schema: schema, isNewer: isNewer, isSetUp: isSetUp, chosen: forgetting(chosen),
      later: later.map(forgetting), stopped: stopped, seen: [], wantsReminder: wantsReminder,
      running: [],
      opened: nil, spent: spent, margins: margins)
  }
}
