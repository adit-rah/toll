import Foundation

/// The numbers someone in trouble can reach, and where each one answers. This is the only place they're
/// written. Compare each with the service's own page before changing it, and before every release.
package struct HelpNumber: Equatable {
  package enum Service { case emergency, crisisCall, crisisText }
  let service: Service
  let place: HelpPlace
  let number: String

  /// Beside each, the page that says so and the day it was read.
  static let all = [
    // canada.ca, "Mental health support: get help", 25 December 2026.
    HelpNumber(service: .emergency, place: .canada, number: "911"),
    // 988.ca/get-help/what-to-expect, 25 December 2026.
    HelpNumber(service: .crisisCall, place: .canada, number: "988"),
    HelpNumber(service: .crisisText, place: .canada, number: "988"),
    // rcmp.ca/en/nunavut/corporate-information/contact-nunavut-rcmp, 25 December 2026. It's an
    // ordinary number: there's no 911.
    HelpNumber(service: .emergency, place: .nunavut, number: "+18679791111"),
    // 988.ca/get-help/what-to-expect, 25 December 2026.
    HelpNumber(service: .crisisCall, place: .nunavut, number: "988"),
    HelpNumber(service: .crisisText, place: .nunavut, number: "988"),
    // cdc.gov/epilepsy/first-aid-for-seizures, and for the territories 911.pr.gov, vitema.vi.gov,
    // ghs.guam.gov, dev.dps.gov.mp and American Samoa's 2015 filing on fcc.gov, 25 December 2026.
    HelpNumber(service: .emergency, place: .unitedStates, number: "911"),
    // 988lifeline.org/get-help, 25 December 2026.
    HelpNumber(service: .crisisCall, place: .unitedStates, number: "988"),
    HelpNumber(service: .crisisText, place: .unitedStates, number: "988"),
  ]

  /// Nil where nobody has checked a number, so it's never a guess.
  package static func number(_ service: Service, in place: HelpPlace) -> String? {
    all.first { $0.service == service && $0.place == place }?.number
  }

  /// As people write it: "9-1-1", "1-867-979-1111". Any other number as it is.
  static func shown(_ number: String) -> String {
    let digits = number.drop { $0 == "+" }
    if number.count == 3 { return number.map(String.init).joined(separator: "-") }
    guard number.hasPrefix("+1"), digits.count == 11, digits.allSatisfy(\.isNumber) else {
      return number
    }
    let parts = [digits.prefix(1), digits.dropFirst().prefix(3), digits.dropFirst(4).prefix(3)]
    return (parts + [digits.suffix(4)]).map(String.init).joined(separator: "-")
  }

  /// Where "Find a helpline" goes.
  static let helplines = URL(string: "https://findahelpline.com")
}

/// Where the phone is now, by its clock: someone who travels needs the numbers that answer there, not
/// the ones from home.
package enum HelpPlace: CaseIterable {
  case canada, nunavut, unitedStates, elsewhere

  package init(_ zone: TimeZone) {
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
  /// An iPhone in Coral Harbour that reports Atikokan's zone, which keeps the same time, gives 911,
  /// where it doesn't answer. Most people in that zone are in Ontario, where it does.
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
