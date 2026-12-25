enum Numbers {
  /// Windows, and links waiting for one, together.
  static let mostFriends = 20
  /// Nothing goes to a friend in these hours, by this phone's clock.
  static let quietHours = 0..<5
  /// Every window is dark in these, by its owner's clock.
  static let nightHours = 0..<6
  static let morningHours = 6..<11
  static let dayHours = 11..<18
  /// Nights a link can be answered for, and how many more until it's given up here.
  static let linkNights = 7
  static let linkRoom = 2
  /// "Most in touch" looks back this far.
  static let touchNights = 28
  static let goToBedsANight = 3
  static let longestName = 40
  /// Presents waiting to be opened, and people taken down who are remembered.
  static let mostPresents = 50
  static let mostLeft = 500
  static let mostSeen = 500
  /// Entries of each list that couldn't be read, kept as they were.
  static let mostUnread = 20
  /// Days until a gift nobody has fetched goes again, twice as long each time.
  static let daysToGiveAgain = 3
  static let mostDaysToGiveAgain = 28
  /// How long something that isn't a note of the day may wait to go.
  static let daysToGo = 14.0
}
