import Foundation
import Promises
import Testing

private func sky(_ name: String) throws -> SkyPlace {
  SkyPlace(of: try #require(TimeZone(identifier: name)))
}

@Suite struct SkyTests {
  @Test func eachZoneHasTheSkyOfItsMainCity() throws {
    let cases: [(String, String, Double, Double)] = [
      ("America/Toronto", "Toronto", 44, -79), ("America/Los_Angeles", "Los Angeles", 34, -118),
      ("Europe/London", "London", 52, 0), ("Asia/Kolkata", "Kolkata", 23, 88),
      ("Australia/Sydney", "Sydney", -34, 151),
      ("America/Argentina/Buenos_Aires", "Buenos Aires", -35, -58),
    ]
    for (zone, city, latitude, longitude) in cases {
      let place = try sky(zone)
      #expect(place.city == city && place.timeZone == zone && !place.corrected)
      #expect(
        abs(place.latitude - latitude) <= 1 && abs(place.longitude - longitude) <= 1, "\(zone)")
    }
  }

  @Test func snowFallsWhereWintersAreCold() throws {
    #expect(try sky("America/Toronto").snowyWinters)
    #expect(try sky("America/Denver").snowyWinters)
    #expect(try !sky("Europe/London").snowyWinters)
    #expect(try !sky("Asia/Singapore").snowyWinters)
  }

  @Test func aZoneWithNoCityGoesByItsHours() throws {
    let zone = try #require(TimeZone(secondsFromGMT: -5 * 3600))
    let place = SkyPlace(of: zone)
    #expect(place.city.isEmpty && place.longitude == -75 && !place.snowyWinters)
    #expect(place.timeZone == zone.identifier)
  }
}
