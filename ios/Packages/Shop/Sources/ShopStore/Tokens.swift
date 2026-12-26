import Foundation

/// The one thing the shop leaves to chance: the id a gift's purchase is known by.
public enum Tokens {
  public static func random() -> UUID { UUID() }
}
