import Foundation

/// Low Power Mode, for what Dusk does more gently while it's on: Tonight's nebula holds still
/// (D145). Read when asked and reported at each change.
@MainActor
public final class LowPower {
  public static let shared = LowPower()

  private var observer: NSObjectProtocol?
  private var report: (@MainActor (Bool) -> Void)?

  private init() {}

  public var isOn: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled }

  /// Reports now and at each change of Low Power Mode.
  public func watch(_ report: @escaping @MainActor (Bool) -> Void) {
    self.report = report
    report(isOn)
    guard observer == nil else { return }
    observer = NotificationCenter.default.addObserver(
      forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
    ) { _ in
      MainActor.assumeIsolated { LowPower.shared.changed() }
    }
  }

  private func changed() {
    report?(isOn)
  }
}
