#if os(iOS)
  @preconcurrency import AVFoundation
  import CoreGraphics
  import Foundation
  import ImageIO
  import UniformTypeIdentifiers
  import WindowEngine

  /// The one place a shared picture or film is written, and it doesn't stay.
  public enum ShareFiles {
    /// The app's caches: in no backup, and iPhone may clear it.
    private static func place(film: Bool) -> URL {
      URL.cachesDirectory.appending(path: ShareCut.fileName(film: film))
    }

    /// When the share sheet closes, and at the next opening.
    public static func clear() {
      for film in [false, true] { try? FileManager.default.removeItem(at: place(film: film)) }
    }

    static func url(film: Bool) -> URL {
      clear()
      return place(film: film)
    }
  }

  struct NotMade: Error {}

  /// The parts of a picture or a frame laid over each other, off the main thread.
  enum Paper {
    static func context(_ memory: UnsafeMutableRawPointer?, bytesPerRow: Int) -> CGContext? {
      CGContext(
        data: memory, width: ShareCut.pixelWidth, height: ShareCut.pixelHeight,
        bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
          | CGBitmapInfo.byteOrder32Little.rawValue)
    }

    /// `place` is in points from the top, and nil for all of it.
    struct Layer: Sendable {
      let image: CGImage
      var place: CGRect?
    }

    static func lay(_ layers: [Layer], on context: CGContext) {
      let all = CGRect(x: 0, y: 0, width: ShareCut.width, height: ShareCut.height)
      context.saveGState()
      context.scaleBy(x: ShareCut.scale, y: ShareCut.scale)
      for layer in layers {
        var place = layer.place ?? all
        // Core Graphics counts from the bottom.
        place.origin.y = ShareCut.height - place.maxY
        context.draw(layer.image, in: place)
      }
      context.restoreGState()
    }

    static func writePicture(_ layers: [Layer], to url: URL) async throws {
      let data = NSMutableData()
      guard let context = context(nil, bytesPerRow: 0) else { throw NotMade() }
      lay(layers, on: context)
      guard let image = context.makeImage(),
        let writer = CGImageDestinationCreateWithData(
          data, UTType.png.identifier as CFString, 1, nil)
      else { throw NotMade() }
      CGImageDestinationAddImage(writer, image, nil)
      guard CGImageDestinationFinalize(writer), let png = ShareCut.stripped(png: data as Data)
      else { throw NotMade() }
      try png.write(to: url, options: .atomic)
    }
  }

  /// A film being written, one frame at a time.
  actor FilmWriter {
    private let url: URL
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let pixels: AVAssetWriterInputPixelBufferAdaptor
    private var count = 0

    init(to url: URL) throws {
      self.url = url
      writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
      input = AVAssetWriterInput(
        mediaType: .video,
        outputSettings: [
          AVVideoCodecKey: AVVideoCodecType.h264,
          AVVideoWidthKey: ShareCut.pixelWidth,
          AVVideoHeightKey: ShareCut.pixelHeight,
        ])
      pixels = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: input,
        sourcePixelBufferAttributes: [
          kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
          kCVPixelBufferWidthKey as String: ShareCut.pixelWidth,
          kCVPixelBufferHeightKey as String: ShareCut.pixelHeight,
        ])
      writer.add(input)
      guard writer.startWriting() else { throw NotMade() }
      writer.startSession(atSourceTime: .zero)
    }

    func add(_ layers: [Paper.Layer]) async throws {
      while !input.isReadyForMoreMediaData {
        guard writer.status == .writing else { throw NotMade() }
        try await Task.sleep(for: .milliseconds(10))
      }
      guard let pool = pixels.pixelBufferPool else { throw NotMade() }
      var made: CVPixelBuffer?
      CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
      guard let buffer = made else { throw NotMade() }
      CVPixelBufferLockBaseAddress(buffer, [])
      let context = Paper.context(
        CVPixelBufferGetBaseAddress(buffer), bytesPerRow: CVPixelBufferGetBytesPerRow(buffer))
      if let context { Paper.lay(layers, on: context) }
      CVPixelBufferUnlockBaseAddress(buffer, [])
      let time = CMTime(value: CMTimeValue(count), timescale: CMTimeScale(ShareCut.framesPerSecond))
      guard context != nil, pixels.append(buffer, withPresentationTime: time) else {
        throw NotMade()
      }
      count += 1
    }

    func finish() async throws {
      input.markAsFinished()
      writer.endSession(
        atSourceTime: CMTime(
          value: CMTimeValue(count), timescale: CMTimeScale(ShareCut.framesPerSecond)))
      await writer.finishWriting()
      guard writer.status == .completed,
        let film = ShareCut.stripped(mp4: try Data(contentsOf: url))
      else { throw NotMade() }
      try film.write(to: url, options: .atomic)
    }

    func stop() {
      if writer.status == .writing { writer.cancelWriting() }
    }
  }
#endif
