/// The sizes everything in one picture shares, and where in it the view stands. All of it comes from
/// the size and where the words are, and none of it from the hour, so the land never moves.
struct Stage {
  var width: Double
  var height: Double
  var horizon: Double
  /// What points in a window file are multiplied by.
  var scale: Double
  var lightWidth: Double
  /// Where the light is across, in its evening and its morning place.
  var evening: Double
  var morning: Double
  var isPage: Bool
  var home: Bool
  /// Whether there's room for what stands nearest, such as a house.
  var tall: Bool
  /// The light and the moon are never above this.
  var ceiling: Double
  /// The land is never above this.
  var reach: Double?
  /// The land turns into the page's ground from here, over so many points. Nil where it doesn't.
  var fade: (from: Double, over: Double)?

  /// No stars above this but at the right edge.
  var starsFrom: Double {
    height > 400 ? ceiling : height < 200 && width > 200 ? 64 : 0
  }

  var lightHeight: Double { lightWidth * Tuning.lightHeightPerWidth }

  init(_ placement: Placement, spec: WindowSpec) {
    let (w, h) = (placement.width, placement.height)
    (width, height, isPage) = (w, h, placement.isPage)
    home = placement.isPage && placement.home && placement.land != nil
    let wordsEnd = placement.words.map(\.maxY).max()
    guard placement.isPage else {
      // Small: the light stands to the side of the words, and rises where it set.
      let wide = w > h * 1.6 && h < 250
      let thumbnail = w < 130
      scale = h < 200 ? min(0.46, w * 1.312 / 390) : h < 400 ? 0.72 : 1
      lightWidth = h < 200 ? min(17, w * 0.103) : 26
      horizon =
        placement.horizon
        ?? (thumbnail
          ? (h * 0.7).rounded() : h < 250 ? h - 24 : max(h - 92, (wordsEnd ?? 0) + 60))
      evening = w * (spec.evening[0] < 0.6 ? 0.6 : wide ? 0.87 : thumbnail ? 0.68 : 0.78)
      if let margin = placement.lightMargin {
        evening = max(evening, w - margin - lightWidth / 2)
      }
      morning = evening
      tall = h >= 190
      ceiling = thumbnail ? 14 : h < 250 ? 20 : 34
      reach = wordsEnd.map { $0 + 8 }
      return
    }

    let k = w / 390
    scale = k
    lightWidth = min(Tuning.lightWidth, w * 0.096)
    (evening, morning) = (w * spec.evening[0], w * spec.morning[0])
    let edge = spec.evening[1] * k
    guard home, let land = placement.land else {
      let house = Tuning.landAbove
      if let land = placement.land {
        tall = land - house >= Tuning.roomForHouse
        horizon = land - (tall ? house : Tuning.landAboveNoHouse)
      } else {
        tall = true
        horizon = placement.horizon ?? h * 0.5
      }
      ceiling = wordsEnd.map { max(Tuning.skyTop, $0 + 9) } ?? Tuning.skyTop
      reach = wordsEnd.map { max(Tuning.skyTop, $0 + 1) } ?? Tuning.skyTop
      if placement.land != nil || h >= 600 {
        fade =
          tall
          ? (horizon + Tuning.fadeBelowHouse, Tuning.fade)
          : (horizon - 4, Tuning.fadeNoHouse)
      }
      return
    }
    var line = land - spec.line * w / 393
    tall = line >= Tuning.homeRoomForHouse
    if !tall { line = max(line, land - Tuning.homeLineNoHouse * k) }
    horizon = min(line + edge, tall ? .infinity : land - Tuning.homeLeastLand)
    ceiling = wordsEnd.map { $0 + 22 } ?? Tuning.skyTop
    reach = horizon - edge - (spec.reach ?? Tuning.homeReach)
    fade = (land - Tuning.homeFadeAbove, Tuning.fade)
  }
}
