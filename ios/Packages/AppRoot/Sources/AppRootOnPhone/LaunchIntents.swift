import AppIntents
import Next
import RunningApp

/// What the app includes so that iPhone finds the buttons of everything it opens.
public struct LaunchIntents: AppIntentsPackage {
  public static var includedPackages: [any AppIntentsPackage.Type] {
    [AppRunIntents.self, NextIntents.self]
  }
}
