import Look

extension BigNumber {
  /// How large the one big thing on a page is. Words there, such as "Locking is off", are as large as a
  /// title once the text is: at the size of the numbers they'd shrink to stay on their line.
  public static func style(_ words: String, home: Bool, _ text: TextSize) -> TypeStyle {
    guard home else { return .number }
    return text.isAccessibility && words.first?.isNumber != true ? .title : .hero
  }
}
