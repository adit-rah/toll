import Foundation

/// The brightest stars: right ascension in hours, declination in degrees, magnitude.
enum Stars {
  static let brightest: [[Double]] = {
    guard let url = Bundle.module.url(forResource: "stars", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let stars = try? JSONDecoder().decode([[Double]].self, from: data)
    else { return [] }
    return stars.filter { $0.count == 3 }
  }()
}
