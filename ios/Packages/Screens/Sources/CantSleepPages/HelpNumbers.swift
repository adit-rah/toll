import Foundation

/// The numbers someone in trouble can reach, and where each one answers. This is the only place they're
/// written. Compare each with the service's own page before changing it, and before every release.
struct HelpNumber: Equatable {
  enum Service { case emergency, crisisCall, crisisText }
  let service: Service
  let place: HelpPlace
  let number: String

  static let all = [
    HelpNumber(service: .emergency, place: .canada, number: "911"),
    HelpNumber(service: .crisisCall, place: .canada, number: "988"),
    HelpNumber(service: .crisisText, place: .canada, number: "988"),
    HelpNumber(service: .crisisCall, place: .nunavut, number: "988"),
    HelpNumber(service: .crisisText, place: .nunavut, number: "988"),
    HelpNumber(service: .emergency, place: .unitedStates, number: "911"),
    HelpNumber(service: .crisisCall, place: .unitedStates, number: "988"),
    HelpNumber(service: .crisisText, place: .unitedStates, number: "988"),
  ]

  /// Nil where nobody has checked a number, so it's never a guess.
  static func number(_ service: Service, in place: HelpPlace) -> String? {
    all.first { $0.service == service && $0.place == place }?.number
  }

  /// Where "Find a helpline" goes.
  static let helplines = URL(string: "https://findahelpline.com")
}

/// Where the phone is now, by its clock: someone who travels needs the numbers that answer there, not
/// the ones from home.
enum HelpPlace: CaseIterable {
  /// Nunavut has no 911. Each community has its own number, so none is right for all of them.
  case canada, nunavut, unitedStates, elsewhere

  init(_ zone: TimeZone) {
    let id = zone.identifier
    self =
      if Self.inNunavut.contains(id) {
        .nunavut
      } else if id.hasPrefix("Canada/") || Self.canadian.contains(id) {
        .canada
      } else if id.hasPrefix("US/") || Self.territories.contains(id)
        || id.hasPrefix("America/Indiana/") || id.hasPrefix("America/Kentucky/")
        || id.hasPrefix("America/North_Dakota/") || Self.american.contains(id)
      { .unitedStates } else { .elsewhere }
  }

  private static let canadian = america(
    """
    St_Johns Halifax Glace_Bay Moncton Goose_Bay Blanc-Sablon Toronto Montreal Nipigon Thunder_Bay
    Atikokan Winnipeg Rainy_River Regina Swift_Current Edmonton Yellowknife Inuvik Creston
    Dawson_Creek Fort_Nelson
    Whitehorse Dawson Vancouver
    """)
  private static let inNunavut = america(
    "Iqaluit Pangnirtung Coral_Harbour Resolute Rankin_Inlet Cambridge_Bay")
  private static let american = america(
    """
    New_York Detroit Louisville Indianapolis Fort_Wayne Knox_IN Chicago Menominee Denver Shiprock
    Boise Phoenix Los_Angeles Anchorage Juneau Sitka Metlakatla Yakutat Nome Adak Atka
    """
  ).union(["Pacific/Honolulu"])
  /// Puerto Rico, the Virgin Islands, Guam, the Northern Marianas and American Samoa.
  private static let territories: Set<String> = [
    "America/Puerto_Rico", "America/St_Thomas", "America/Virgin", "Pacific/Guam",
    "Pacific/Saipan", "Pacific/Pago_Pago", "Pacific/Samoa",
  ]

  private static func america(_ cities: String) -> Set<String> {
    Set(cities.split(whereSeparator: \.isWhitespace).map { "America/\($0)" })
  }
}
