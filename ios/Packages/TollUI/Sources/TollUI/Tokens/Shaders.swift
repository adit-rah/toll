import SwiftUI

/// Typed wrappers around the app's compiled Metal shader library (`ios/App/DuskShaders.metal`).
/// Each shader enables `dithersColor` and applies TPDF dither so dark gradients avoid OLED banding.
public enum DuskShader {
  public static func tonightSky(
    size: CGSize, holdsTo: CGFloat, tilt: CGPoint, ditherStrength: Float = 1.0,
    stop0: Color, stop1: Color, stop2: Color, background: Color, horizonGlow: Color
  ) -> Shader {
    var shader = ShaderLibrary.default.duskTonightSky(
      .float2(size), .float(Float(holdsTo)), .float2(Float(tilt.x), Float(tilt.y)),
      .float(ditherStrength), .color(stop0), .color(stop1), .color(stop2), .color(background),
      .color(horizonGlow))
    shader.dithersColor = true
    return shader
  }

  public static func tonightNebula(
    size: CGSize, time: TimeInterval, tilt: CGPoint, strength: Float, color: Color
  ) -> Shader {
    var shader = ShaderLibrary.default.duskTonightNebula(
      .float2(size), .float(Float(time)), .float2(Float(tilt.x), Float(tilt.y)),
      .float(strength), .color(color))
    shader.dithersColor = true
    return shader
  }

  public static func yourSky(
    size: CGSize, glowReach: CGFloat, atmosphereFadeIn: CGFloat, tilt: CGPoint,
    ditherStrength: Float = 1.0, stop0: Color, stop1: Color, stop2: Color, stop3: Color,
    glow: Color, dust: Color
  ) -> Shader {
    var shader = ShaderLibrary.default.duskYourSky(
      .float2(size), .float(Float(glowReach)), .float(Float(atmosphereFadeIn)),
      .float2(Float(tilt.x), Float(tilt.y)), .float(ditherStrength), .color(stop0),
      .color(stop1), .color(stop2), .color(stop3), .color(glow), .color(dust))
    shader.dithersColor = true
    return shader
  }

  public static func moon(
    size: CGSize, radius: CGFloat, terminator: Double, litOnRight: Bool, fraction: Double,
    color: Color
  ) -> Shader {
    var shader = ShaderLibrary.default.duskMoon(
      .float2(size), .float(Float(radius)), .float(Float(terminator)),
      .float(litOnRight ? 1 : 0), .float(Float(fraction)), .color(color))
    shader.dithersColor = true
    return shader
  }

  public static func dawn(
    size: CGSize, progress: Double, wash: Double, warmth: Double, reduceMotion: Bool
  ) -> Shader {
    var shader = ShaderLibrary.default.duskDawn(
      .float2(size), .float(Float(progress)), .float(Float(wash)), .float(Float(warmth)),
      .float(reduceMotion ? 1 : 0))
    shader.dithersColor = true
    return shader
  }

  public static func paperGrain(strength: Float = 0.011) -> Shader {
    var shader = ShaderLibrary.default.duskPaperGrain(.float(strength))
    shader.dithersColor = true
    return shader
  }
}
