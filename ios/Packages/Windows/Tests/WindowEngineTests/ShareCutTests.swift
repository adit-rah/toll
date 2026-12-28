import Foundation
import Promises
import Testing
import WindowEngine

struct ShareCutTests {
  private let lake = WindowID(rawValue: "lake")

  @Test func theSameHourAndSkyWhoeverAndWheneverItIs() {
    let facts = ShareCut.facts(lake, film: true)
    #expect(facts.sky.timeZone == "GMT")
    #expect(!facts.sky.snowyWinters)
    #expect(facts.span?.contains(facts.now) == false)
    #expect(facts == ShareCut.facts(lake, film: true))
  }

  @Test func theLightIsStillUp() {
    let placement = Placement(width: ShareCut.width, height: ShareCut.height)
    let picture = WindowEngine().draw(ShareCut.facts(lake, film: false), placement)
    #expect(picture.below.contains { $0.role == .light })
    #expect(picture.grain == 0)
  }

  @Test func aFilmIsSixSecondsAndAPictureStandsStill() {
    #expect(ShareCut.facts(lake, film: true).moves)
    #expect(!ShareCut.facts(lake, film: false).moves)
    #expect(Double(ShareCut.frames) / Double(ShareCut.framesPerSecond) == 6)
    let first = ShareCut.date(ofFrame: 0)
    #expect(ShareCut.date(ofFrame: ShareCut.frames).timeIntervalSince(first) == 6)
  }

  @Test func theSizeIsAPhonesInWholeEvenPixels() {
    #expect(ShareCut.pixelWidth == 1080)
    #expect(ShareCut.pixelHeight == 1920)
  }

  @Test func aFilmThatCantBeMadeBecomesThePicture() {
    #expect(ShareCut.tries(film: true, lowPower: false) == [true, false])
    #expect(ShareCut.tries(film: true, lowPower: true) == [false])
    #expect(ShareCut.tries(film: false, lowPower: true) == [false])
  }

  private func chunk(_ name: String, _ body: [UInt8]) -> [UInt8] {
    [0, 0, 0, UInt8(body.count)] + Array(name.utf8) + body + [1, 2, 3, 4]
  }

  @Test func aPictureKeepsOnlyWhatDrawsIt() {
    let signature: [UInt8] = [137, 80, 78, 71, 13, 10, 26, 10]
    let kept = chunk("IHDR", [1]) + chunk("sRGB", [0])
    let rest = chunk("IDAT", [5, 6]) + chunk("IEND", [])
    let extra = chunk("eXIf", [9]) + chunk("tIME", [9]) + chunk("tEXt", [9]) + chunk("iTXt", [9])
    let stripped = ShareCut.stripped(png: Data(signature + kept + extra + rest))
    #expect(stripped == Data(signature + kept + rest))
    #expect(ShareCut.stripped(png: Data([1, 2, 3])) == nil)
  }

  private func atom(_ name: String, _ body: [UInt8]) -> [UInt8] {
    [0, 0, 0, UInt8(body.count + 8)] + Array(name.utf8) + body
  }

  @Test func aFilmSaysNothingAboutWhenItWasMade() {
    // Version 0 keeps two times of 4 bytes, version 1 two of 8, each after 4 bytes.
    let short = [0, 0, 0, 0] + [UInt8](repeating: 7, count: 8) + [3]
    let long = [1, 0, 0, 0] + [UInt8](repeating: 7, count: 16) + [3]
    let blank = [0, 0, 0, 0] + [UInt8](repeating: 0, count: 8) + [3]
    let blankLong = [1, 0, 0, 0] + [UInt8](repeating: 0, count: 16) + [3]
    func film(_ a: [UInt8], _ b: [UInt8]) -> Data {
      let track = atom("trak", atom("tkhd", a) + atom("mdia", atom("mdhd", b)))
      return Data(atom("ftyp", [1]) + atom("moov", atom("mvhd", a) + track) + atom("mdat", [7]))
    }
    #expect(ShareCut.stripped(mp4: film(short, long)) == film(blank, blankLong))
  }

  @Test func aFilmWithSomethingElseInItIsNotShared() {
    let film = atom("moov", atom("udta", [1])) + atom("mdat", [7])
    let blanked = atom("moov", atom("free", [0])) + atom("mdat", [7])
    #expect(ShareCut.stripped(mp4: Data(film)) == Data(blanked))
    #expect(ShareCut.stripped(mp4: Data([0, 0, 0, 99, 1, 2, 3, 4])) == nil)
  }
}
