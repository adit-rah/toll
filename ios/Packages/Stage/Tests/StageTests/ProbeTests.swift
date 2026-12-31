#if os(macOS)
  import AppKit
  import Foundation
  import Promises
  import StageRules
  import SwiftUI
  import Testing

  @testable import Stage

  @MainActor @Suite(.serialized) struct ProbeTests {
    private struct Pixels {
      let wide: Int, high: Int
      let bytes: [UInt8]
      let row: Int, each: Int
      init(_ image: NSBitmapImageRep) throws {
        (wide, high) = (image.pixelsWide, image.pixelsHigh)
        (row, each) = (image.bytesPerRow, image.bitsPerPixel / 8)
        bytes = Array(UnsafeBufferPointer(start: try #require(image.bitmapData), count: row * high))
      }
      func at(_ x: Int, _ y: Int) -> Int {
        Int(bytes[y * row + min(max(x, 0), wide - 1) * each + 1])
      }
      func sum(_ y: Int, _ other: Pixels, dx: Int, dy: Int) -> Int {
        guard (0..<high).contains(y + dy) else { return .max / 4096 }
        return (0..<wide).reduce(0) { $0 + abs(at($1 + dx, y + dy) - other.at($1, y)) }
      }
    }

    /// For every band of 12 points: how far it's off as it is, and by how many pixels it fits best.
    private func bands(_ ends: NSBitmapImageRep, _ whole: NSBitmapImageRep) throws -> String {
      let (a, b) = (try Pixels(ends), try Pixels(whole))
      let scale = a.wide / 393
      var said: [String] = []
      for top in stride(from: 0, to: a.high, by: 12 * scale) {
        let rows = top..<min(top + 12 * scale, a.high)
        let now = rows.reduce(0) { $0 + a.sum($1, b, dx: 0, dy: 0) }
        guard now > 200 else { continue }
        // Where the middle of the ink is, in points: finer than a pixel.
        func middle(_ p: Pixels) -> (Double, Double, Double) {
          var (x, y, all) = (0.0, 0.0, 0.0)
          for row in rows {
            let ground = p.at(p.wide - 2, row)
            for at in 0..<p.wide {
              let ink = Double(abs(p.at(at, row) - ground))
              (x, y, all) = (x + ink * Double(at), y + ink * Double(row), all + ink)
            }
          }
          return (x / max(all, 1) / Double(scale), y / max(all, 1) / Double(scale), all)
        }
        let (one, two) = (middle(a), middle(b))
        said.append(
          String(
            format: "y%d %d dx%.2f dy%.2f ink%.2f", top / scale, now, one.0 - two.0, one.1 - two.1,
            one.2 / max(two.2, 1)))
      }
      return "x\(scale) " + (said.isEmpty ? "same" : said.joined(separator: " "))
    }

    private func wait(_ seconds: Double) async throws {
      try await Task.sleep(for: .seconds(seconds))
    }

    @Test func howFarTheWordsAreOff() async throws {
      for (name, by) in [("whole", 16.0), ("fractions", 18.75), ("tiny", 18.1), ("none", 0)] {
        for lets in [40.0, 250] {
          let phone = Phone()
          _ = try await phone.still()
          phone.take(.open(.list))
          try await wait(0.05)
          let stage = try #require(phone.now.stage)
          stage.beginDragBack(width: 393)
          for step in 1...8 where by > 0 {
            stage.dragBack(BackDrag(across: by * Double(step), down: 0))
            try await wait(0.016)
          }
          stage.endDragBack(BackDrag(across: lets, down: 0), width: 393)
          _ = try await phone.still()
          let page = try #require(phone.now.stage?.pageID)
          let fresh = Phone(at: page, phone.now.moment)
          _ = try await fresh.still()
          var line =
            "\(name) \(lets) \(page.rawValue): \(try bands(phone.picture(), fresh.picture()))"
          try await wait(2)
          phone.now.moment.now += 1
          phone.now.revision += 1
          _ = try await phone.still()
          line += "; drawn again \(try bands(phone.picture(), fresh.picture()))"
          phone.close()
          fresh.close()
          Issue.record(Comment(rawValue: "PROBE \(line)"))
        }
      }
    }

    /// How long nothing is seen between two pages with Reduce Motion.
    @Test func howLongNothingIsSeen() async throws {
      for busy in [false, true] {
        for (from, to) in [
          (PageID.tonight, PageID.question), (.question, .tonight), (.tonight, .settings),
        ] {
          let phone = Phone(at: from, lessMotion: true)
          let old = try await phone.still()
          let hold = busy ? Phone.busy() : nil
          for _ in 0..<3 {
            phone.take(.open(to))
            let film = try await phone.film(0.9)
            _ = try await phone.still()
            // The most any point is away from the ground beside it: words.
            let ink = try film.map { shot in
              let now = try #require(Drawing(shot.1))
              return (
                shot.0,
                now.colors.indices.map { at in
                  let d = now.colors[at] - now.colors[at / now.wide * now.wide + now.wide - 2]
                  return max(abs(d.x), abs(d.y), abs(d.z))
                }.max() ?? 0
              )
            }
            let steps = ink.filter { $0.0 > 0.08 && $0.0 < 0.4 }
              .map { "\(Int($0.0 * 1000)):\(Int($0.1 * 100))" }.joined(separator: " ")
            Issue.record(
              Comment(rawValue: "PROBE \(busy) \(from.rawValue)>\(to.rawValue) \(steps)"))
            phone.take(.open(from))
            _ = try await phone.still()
          }
          _ = old
          hold?.cancel()
          phone.close()
        }
      }
    }
  }
#endif
