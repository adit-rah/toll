/// The part that can turn what someone says into words.
@MainActor public protocol HearingPart: HostedPart {
  /// False when this iPhone can't, or the microphone won't start.
  func listen() -> Bool
  /// Everything heard since `listen`. The microphone is off once this is called.
  func heard() async -> String
}
