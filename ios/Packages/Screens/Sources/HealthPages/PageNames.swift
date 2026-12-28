import Promises

extension PageID {
  /// The health question. It comes before the first earlier lock, nap or test anyone is offered.
  public static let healthCheck = PageID("health-check")
  public static let testsOff = PageID("tests-off")
  /// Asked once, two weeks in, of someone who has trouble sleeping.
  public static let healthSigns = PageID("health-signs")
  /// The same question after "Most days" sleepy, which ends at a doctor whatever is ticked.
  public static let signsWhenSleepy = PageID("signs-when-sleepy")
  static let seeADoctor = PageID("see-a-doctor")
  public static let doctorNotes = PageID("doctor-notes")
}
