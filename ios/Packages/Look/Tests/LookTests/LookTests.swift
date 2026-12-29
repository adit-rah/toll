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

private let pairs: [Pair] = [
  words("list words", Palette.lists.text, Colors.listPage),
  words("main button", Palette.lists.onMainButton, Colors.mainButton),
  words("second words on a list", Palette.lists.secondText, Colors.listPage),
  words("second words by day", Palette.day.secondText, Colors.listPage),
  words("second words in the evening", Palette.evening.secondText, Colors.listPage),
  words("second words once locked", Palette.locked.secondText, Colors.lockedPage),
  words("second words awake", Palette.awakeAtNight.secondText, Colors.awakePage),
  words("second words on paper", Palette.paper.secondText, Colors.paperPage),
  words("locked words", Palette.locked.text, Colors.lockedPage),
  words("locked button", Palette.locked.onMainButton, Colors.lockedMainButton),
  words("awake words", Palette.awakeAtNight.text, Colors.awakePage),
  words("paper words", Palette.paper.text, Colors.paperPage),
  words("paper button", Palette.paper.onMainButton, Palette.paper.text),
  words("delete on a list", Colors.delete, Colors.listPage),
  words("delete once locked", Colors.delete, Colors.lockedPage),
  words("driving warning", Colors.onMainButton, Colors.warning),
  shape("awake outline", Colors.awakeOutline, Colors.awakePage),
  shape("first data on a list", Colors.dataFirst, Colors.listPage),
  shape("second data on a list", Colors.dataSecond, Colors.listPage),
  shape("chosen card", Palette.lists.chosenLine, Colors.listPage),
]

@Test(arguments: 0..<pairs.count)
func everyPairReads(index: Int) {
  let pair = pairs[index]
  let found = pair.front.contrast(on: pair.back)
  #expect(found >= pair.least, "\(pair.testDescription): \(found)")
}

@Test func secondWordsAreSofterThanNames() {
  for palette in Palette.all {
    let page = palette.page ?? Colors.listPage
    #expect(palette.secondText.contrast(on: page) < palette.text.contrast(on: page))
  }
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
  #expect(Metrics.Button.height >= Metrics.tap && Metrics.Row.oneLine >= Metrics.tap)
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
