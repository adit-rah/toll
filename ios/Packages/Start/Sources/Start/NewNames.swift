/// iPhone can give a chosen app a new name, and the lock only knows the one it was given.
public enum NewNames {
  /// `old` and `new` are the same lists, each as iPhone named it before and names it now.
  public static func areWorthTelling<Name: Hashable>(_ old: [Set<Name>], _ new: [Set<Name>]) -> Bool
  {
    old != new && zip(old, new).allSatisfy { $1.count >= $0.count }
  }
}
