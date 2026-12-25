import Foundation
import Promises
import Testing

@testable import WindowEngine

/// 400 random moments and places, with what the `ephem` astronomy library says about each
/// (Fixtures/make-sky.py). Ours is a much shorter sum, so these are how good it has to be.
private let references: [[Double]] = {
  guard let url = Bundle.module.url(forResource: "Fixtures/sky", withExtension: "json"),
    let data = try? Data(contentsOf: url),
    let rows = try? JSONDecoder().decode([[Double]].self, from: data)
  else { return [] }
  return rows
}()

private func apart(_ a: Double, _ b: Double) -> Double {
  abs((a - b + 180).wrapped(360) - 180)
}

/// The angle between two directions in the sky.
private func separation(_ alt1: Double, _ az1: Double, _ alt2: Double, _ az2: Double) -> Double {
  let (a, b) = (Sky.radians(alt1), Sky.radians(alt2))
  let c = sin(a) * sin(b) + cos(a) * cos(b) * cos(Sky.radians(az1 - az2))
  return Sky.degrees(acos(c.clamped(-1, 1)))
}

@Test func theMoonIsRightFor400Nights() {
  #expect(references.count == 400)
  for row in references {
    let moon = Moon(at: Date(timeIntervalSince1970: row[0]), latitude: row[1], longitude: row[2])
    #expect(abs(moon.lit - row[3]) < 0.012, "lit at \(row[0])")
    #expect(separation(moon.altitude, moon.azimuth, row[4], row[5]) < 1.3, "place at \(row[0])")
    // Which way it faces matters only when there's a shape to see.
    if row[3] > 0.05, row[3] < 0.95 {
      #expect(apart(moon.tilt, row[6]) < 4, "tilt at \(row[0]): \(moon.tilt) and \(row[6])")
    }
  }
}

@Test func theStarsAreWhereTheyStand() {
  for row in references {
    let day = Sky.julianDay(Date(timeIntervalSince1970: row[0]))
    let ours = Sky.altitudeAzimuth(
      rightAscension: row[7], declination: row[8], latitude: row[1], longitude: row[2], day: day)
    // The list's places are those of the year 2000; the sky has since turned by under half a degree.
    #expect(separation(ours.altitude, ours.azimuth, row[9], row[10]) < 0.6, "at \(row[0])")
  }
}

/// Times from the almanac, the sky's own calendar.
@Test(arguments: [
  ("2026-12-24T01:28:00Z", 1.0), ("2025-03-14T06:55:00Z", 1.0), ("2024-04-08T18:21:00Z", 0.0),
])
func fullAndNewMoonsFallOnTheirDays(when: String, lit: Double) throws {
  let date = try #require(ISO8601DateFormatter().date(from: when))
  #expect(abs(Moon(at: date, latitude: 43.65, longitude: -79.38).lit - lit) < 0.005)
}

@Test func theMoonFacesTheSunFromBothHalvesOfTheWorld() throws {
  // A young moon after sunset is lit from below and to the right in Toronto, and from below and to
  // the left in Sydney.
  let format = ISO8601DateFormatter()
  let north = try #require(format.date(from: "2026-01-21T23:00:00Z"))
  let south = try #require(format.date(from: "2026-01-21T10:00:00Z"))
  let toronto = Moon(at: north, latitude: 43.65, longitude: -79.38)
  let sydney = Moon(at: south, latitude: -33.87, longitude: 151.21)
  #expect(toronto.tilt > 180 && toronto.tilt < 270)
  #expect(sydney.tilt > 90 && sydney.tilt < 180)
}

private func sunset(_ day: String, _ latitude: Double, _ longitude: Double) -> Date? {
  guard let noon = ISO8601DateFormatter().date(from: "\(day)T12:00:00Z") else { return nil }
  let start = noon.addingTimeInterval(-longitude / 15 * 3600)
  return (1...(12 * 60)).lazy.map { start.addingTimeInterval(Double($0) * 60) }.first {
    Sky.sunAltitude(latitude: latitude, longitude: longitude, date: $0) < -0.57
  }
}

@Test(arguments: [
  ("2026-03-20", 43.65, -79.38, "2026-03-20T23:30:00Z"),
  ("2026-06-21", 43.65, -79.38, "2026-06-22T01:03:00Z"),
  ("2026-09-23", 43.65, -79.38, "2026-09-23T23:13:00Z"),
  ("2026-12-21", 43.65, -79.38, "2026-12-21T21:44:00Z"),
  ("2026-06-21", 49.28, -123.12, "2026-06-22T04:22:00Z"),
  ("2026-12-21", 51.51, -0.13, "2026-12-21T15:53:00Z"),
])
func sunsetFollowsTheSeason(day: String, latitude: Double, longitude: Double, known: String) throws
{
  let found = try #require(sunset(day, latitude, longitude))
  let expected = try #require(ISO8601DateFormatter().date(from: known))
  #expect(abs(found.timeIntervalSince(expected)) < 4 * 60)
}

@Test func inTheFarNorthTheSunMayNeitherSetNorRise() {
  #expect(sunset("2026-06-21", 69.65, 18.96) == nil)
  let format = ISO8601DateFormatter()
  let tromso = SkyPlace(
    city: "Tromsø", latitude: 69.65, longitude: 18.96, timeZone: "Europe/Oslo",
    snowyWinters: true)
  // Nothing will lock, so the sky follows the sun alone: still day at 8 pm in June, already evening
  // at 2 pm in December.
  let june = format.date(from: "2026-06-21T18:00:00Z")
  let december = format.date(from: "2026-12-21T13:00:00Z")
  #expect(june.map { Moment(now: $0, span: nil, sky: tromso)[.day] > 0.5 } == true)
  #expect(december.map { Moment(now: $0, span: nil, sky: tromso)[.eve] > 0.9 } == true)
}
