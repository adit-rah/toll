import Foundation
import Look
import Testing

private struct Pair: CustomTestStringConvertible {
  let testDescription: String
  let front: RGB
  let back: RGB
  let least: Double
}

private func words(_ what: String, _ front: RGB, _ back: RGB) -> Pair {
  Pair(testDescription: what, front: front, back: back, least: Contrast.words)
}

private func shape(_ what: String, _ front: RGB, _ back: RGB) -> Pair {
  Pair(testDescription: what, front: front, back: back, least: Contrast.shapes)
}

/// The page of an hour, and what stands on it.
private func page(_ name: String, _ palette: Palette) -> [Pair] {
  let grounds = [
    ("the page", palette.ground), ("a block", palette.block.over(palette.ground)),
    ("the tabs", palette.bar),
  ]
  return grounds.flatMap { surface, ground in
    [
      words("words, \(name), on \(surface)", palette.text, ground),
      words("second words, \(name), on \(surface)", palette.secondText, ground),
    ]
  } + [
    words("the chosen tab, \(name)", palette.text, palette.block.over(palette.bar)),
    words("main button, \(name)", palette.onMainButton, palette.mainButton),
    shape("main button against \(name)", palette.mainButton, palette.ground),
    words("delete, \(name)", Colors.delete, palette.ground),
    shape("first data, \(name)", Colors.dataFirst, palette.ground),
  ]
}

private let hours: [(String, Hour)] = [
  ("evening", .evening), ("late", .late), ("locked", .locked), ("dawn", .dawn), ("day", .day),
]

private let others: [Pair] = [
  words("words on a widget", Colors.text, Colors.listPage),
  words("words on a page that was left alone", Hour.locked.secondText, Colors.leftAlone),
  words("words on paper", Palette.paper.text, Palette.paper.ground),
  words("second words on paper", Palette.paper.secondText, Palette.paper.ground),
  words("paper button", Palette.paper.onMainButton, Palette.paper.mainButton),
  words("driving warning", Colors.onMainButton, Colors.warning),
  shape("second data in the evening", Colors.dataSecond, Hour.evening.ground),
]

/// The five hours, every one on its way to the next, and the near land of the palest view.
private let pairs: [Pair] = {
  var all = others
  for (index, one) in hours.enumerated() {
    let next = hours[(index + 1) % hours.count]
    all += page("\(one.0) on snow", Palette(one.1, land: RGB(0x4e6077)))
    for tenth in 0..<10 {
      let share = Double(tenth) / 10
      let hour = Hour.mixed([(one.1, 1 - share), (next.1, share)]) ?? one.1
      all += page("\(tenth) tenths from \(one.0) to \(next.0)", Palette(hour))
    }
  }
  return all
}()

@Test(arguments: 0..<pairs.count)
func everyPairReads(index: Int) {
  let pair = pairs[index]
  let found = pair.front.contrast(on: pair.back)
  #expect(found >= pair.least, "\(pair.testDescription): \(found)")
}

@Test func secondWordsAreSofterThanNames() {
  for palette in Hour.named.map({ Palette($0) }) + [.paper] {
    #expect(
      palette.secondText.contrast(on: palette.ground) < palette.text.contrast(on: palette.ground))
  }
}

private func near(_ one: RGB, _ hex: UInt32, within steps: Double = 1.01) -> Bool {
  let other = RGB(hex)
  return [one.red - other.red, one.green - other.green, one.blue - other.blue].allSatisfy {
    abs($0) <= steps / 255
  }
}

@Test func anHourOfTheEveningIsAMixOfItsTwoEnds() {
  #expect(Hour.evening(0) == .evening && Hour.evening(1) == .late && Hour.evening(3) == .late)
  for (gone, ground, second) in [
    (0.25, 0x16142c, 0xb6b4d1), (0.5, 0x121127, 0xb4b3d0), (0.75, 0x0e0e22, 0xb1b2ce),
  ] as [(Double, UInt32, UInt32)] {
    let hour = Hour.evening(gone)
    #expect(near(hour.ground, ground) && near(hour.secondText, second), "\(gone)")
  }
}

@Test func aMixOfHoursTakesSoMuchOfEach() {
  #expect(Hour.mixed([]) == nil && Hour.mixed([(.day, 0)]) == nil)
  #expect(Hour.mixed([(.day, 1)]) == .day)
  #expect(Hour.mixed([(.dawn, 0), (.day, 1)]) == .day)
  let third = Hour.mixed([(.evening, 1), (.late, 1), (.locked, 1)])
  let red = (Double(0x19 + 0x0b + 0x06) / 3) / 255
  #expect(abs((third?.ground.red ?? 0) - red) < 0.001)
}

@Test func aPalerLandIsDarkenedUntilItsWordsReadAndADarkOneIsLeft() {
  for (land, hour, ground) in [
    (0x142a42, .evening, 0x12233a), (0x41687b, .dawn, 0x263c4e), (0x456482, .day, 0x283a52),
    (0x4e6077, .dawn, 0x2c384c), (0x26324c, .evening, 0x1a2239), (0x1a1d38, .evening, 0x1a1d38),
    (0x050c18, .locked, 0x050c18), (0x3a4059, .dawn, 0x3a4059), (0x37445e, .day, 0x37445e),
  ] as [(UInt32, Hour, UInt32)] {
    // Whole numbers of a color or not decides between two steps of darkening.
    #expect(near(Palette.ground(RGB(land), hour), ground, within: 5), "\(String(land, radix: 16))")
  }
}

@Test func aGapLosesWhatTheLinesAlreadyLeaveEmpty() {
  // From a title to its words: 40 for 34 leaves 8.1, and 24 for 17 leaves 6.05.
  #expect(abs(TypeStyle.title.empty - 8.1) < 0.001 && abs(TypeStyle.lead.empty - 6.05) < 0.001)
  #expect(abs(Gap.words.between(TypeStyle.title.empty, TypeStyle.lead.empty) - 5.85) < 0.001)
  #expect(Gap.allCases.map(\.rawValue) == [10, 12, 16, 20, 24, 32, 48, 56])
}

@Test func contrastIsMeasuredAsTheStandardDoes() {
  #expect(abs(RGB(0xffffff).contrast(on: RGB(0x000000)) - 21) < 0.001)
  #expect(RGB(0xffffff, alpha: 0).contrast(on: RGB(0x123456)) == 1)
}

@Test func wordsOnASkyTakeTheInkThatReads() {
  #expect(Palette.ink(onSky: RGB(0x86b0d6)) == Colors.textOnDaySky)
  #expect(Palette.ink(onSky: RGB(0x081731)) == Colors.text)
}

@Test func nothingIsSmallerThan15AndEverySizeGrows() {
  #expect(TypeStyle.all.allSatisfy { $0.size >= 15 && $0.lineHeight >= $0.size })
}

@Test func theFontAndItsLicenseAreInThePackage() throws {
  let font = try Data(contentsOf: #require(FontFile.url))
  #expect(font.count > 50_000)
  let license = try String(contentsOf: #require(FontFile.license), encoding: .utf8)
  #expect(license.contains("SIL OPEN FONT LICENSE"))
}

@Test func nothingTappedIsSmallerThanAFingertip() {
  #expect(Metrics.Button.height >= Metrics.tap && Metrics.Row.coming >= Metrics.tap)
  #expect(Metrics.HalfAsleep.button > Metrics.Button.height)
}

@Test func boldTextMakesEveryStyleOneWeightHeavier() {
  for style in TypeStyle.all {
    #expect(style.weight(boldText: false) == style.weight)
    #expect(style.weight(boldText: true).rawValue == style.weight.rawValue + 100)
  }
  #expect(TypeStyle.Weight.bold.bolder == .bold)
  #expect(TypeStyle.body.face(boldText: false) == "Figtree-Regular")
  #expect(TypeStyle.body.face(boldText: true) == "Figtree-Medium")
  #expect(TypeStyle.title.face(boldText: true) == "Figtree-SemiBold")
  #expect(TypeStyle.button.face(boldText: true) == "Figtree-Bold")
}

/// A face that isn't in the file would fall back to another font without a word.
@Test(arguments: TypeStyle.Weight.allCases)
func theFontHasTheFace(weight: TypeStyle.Weight) throws {
  let font = try Data(contentsOf: #require(FontFile.url))
  let name = try #require(weight.faceName.data(using: .utf16BigEndian))
  #expect(font.range(of: name) != nil)
}
