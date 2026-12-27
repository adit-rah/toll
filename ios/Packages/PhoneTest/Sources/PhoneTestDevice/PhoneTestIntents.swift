#if os(iOS)
  import AppIntents

  /// iPhone finds the test alarms' buttons only when the app includes this.
  public struct PhoneTestIntents: AppIntentsPackage {}
#endif
