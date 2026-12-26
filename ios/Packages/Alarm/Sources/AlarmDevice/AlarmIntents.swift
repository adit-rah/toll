#if canImport(AlarmKit)
  import AppIntents

  /// iPhone finds the alarm's buttons only when the app includes this.
  public struct AlarmIntents: AppIntentsPackage {}
#endif
