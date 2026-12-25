import PhoneTestDevice

/// What the new app does as it starts, before anything is on screen.
@MainActor
public enum NextLaunch {
  public static func resume() {
    PhoneTestLaunch.resume()
  }
}
