#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

namespace {

// Jorge Jimenez's Interleaved Gradient Noise: low-discrepancy screen-space dither that removes
// 8-bit OLED banding without visible sparkle.
float ign(float2 p) {
  return fract(52.9829189f * fract(dot(p, float2(0.06711056f, 0.00583715f))));
}

float tpdfDither(float2 p) {
  return (ign(p) + ign(p + float2(17.13f, 29.71f)) - 1.0f);
}

float hash21(float2 p) {
  p = fract(p * float2(123.34f, 456.21f));
  p += dot(p, p + 45.32f);
  return fract(p.x * p.y);
}

float vnoise(float2 p) {
  float2 i = floor(p);
  float2 f = fract(p);
  float2 u = f * f * (3.0f - 2.0f * f);
  float a = hash21(i);
  float b = hash21(i + float2(1.0f, 0.0f));
  float c = hash21(i + float2(0.0f, 1.0f));
  float d = hash21(i + float2(1.0f, 1.0f));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(float2 p) {
  float value = 0.0f;
  float amp = 0.5f;
  float2x2 rot = float2x2(0.8f, 0.6f, -0.6f, 0.8f);
  for (int i = 0; i < 4; ++i) {
    value += amp * vnoise(p);
    p = rot * p * 2.03f + float2(1.7f, 9.2f);
    amp *= 0.5f;
  }
  return value;
}

float ease(float edge0, float edge1, float x) {
  float t = clamp((x - edge0) / max(edge1 - edge0, 1e-4f), 0.0f, 1.0f);
  return t * t * (3.0f - 2.0f * t);
}

}  // namespace

/// Tonight's sky gradient and curved twilight horizon scatter, with IGN/TPDF dithering so dark
/// amber-to-plum transitions stay velvety on OLED panels.
[[stitchable]] half4 duskTonightSky(
  float2 position, half4 color, float2 size, float holdsTo, float2 tilt,
  float ditherStrength, half4 stop0, half4 stop1, half4 stop2, half4 bgColor, half4 horizonGlow
) {
  float2 uv = position / max(size, float2(1.0f));
  float h = max(holdsTo, 0.1f);
  float3 c0 = float3(stop0.rgb);
  float3 c1 = float3(stop1.rgb);
  float3 c2 = float3(stop2.rgb);
  float3 bg = float3(bgColor.rgb);

  // Smooth Hermite gradient through the upper sky, holding through `holdsTo`, then fading cleanly
  // into the page background.
  float3 rgb;
  if (uv.y < h * 0.45f) {
    rgb = mix(c0, c1, ease(0.0f, h * 0.45f, uv.y));
  } else if (uv.y < h * 0.82f) {
    rgb = mix(c1, c2, ease(h * 0.45f, h * 0.82f, uv.y));
  } else if (uv.y < h) {
    rgb = c2;
  } else {
    float t = ease(h, 1.0f, uv.y);
    rgb = mix(c2, bg, t);
  }

  // Subtle curved atmospheric horizon scatter sitting softly beneath the hero area.
  float2 glowCenter = float2(0.5f + tilt.x * 0.05f, h * 0.78f);
  float2 gd = (uv - glowCenter) / float2(0.92f, max(0.20f, h * 0.56f));
  float glow = exp(-dot(gd, gd) * 2.4f) * (1.0f - ease(h * 0.90f, 1.0f, uv.y));
  rgb += float3(horizonGlow.rgb) * glow;

  float ditherMask =
    (1.0f - ease(0.92f, 1.0f, uv.y)) * ease(0.0f, 0.015f, max(rgb.r, max(rgb.g, rgb.b)));
  rgb += tpdfDither(position) * (ditherStrength / 255.0f) * ditherMask;
  return half4(half3(clamp(rgb, 0.0f, 1.0f)) * color.a, color.a);
}

/// Organic domain-warped FBM twilight wisps masked around Tonight's text boxes so contrast floors
/// stay untouched.
[[stitchable]] half4 duskTonightNebula(
  float2 position, half4 color, float2 size, float time, float2 tilt, float strength,
  half4 nebulaColor
) {
  if (strength <= 0.001f) {
    return half4(0.0h);
  }
  float2 uv = position / max(size, float2(1.0f));
  float2 center = float2(0.73f, 0.16f) + tilt * float2(0.025f, 0.015f);
  float2 rel = (uv - center) / float2(0.36f, 0.21f);
  float envelope = exp(-dot(rel, rel) * 1.45f) * (1.0f - ease(0.42f, 0.68f, uv.y));
  if (envelope <= 0.004f) {
    return half4(0.0h);
  }

  float t = time * 0.018f;
  float2 p = uv * float2(3.4f, 4.2f) + float2(t, -t * 0.65f);
  float2 warp = float2(fbm(p), fbm(p + float2(5.2f, 1.3f)));
  float wisps = fbm(p + warp * 1.15f - float2(t * 0.5f, t * 0.3f));
  float density = ease(0.28f, 0.85f, wisps) * envelope;
  float alpha = clamp(density * strength, 0.0f, 1.0f) * float(color.a);
  float3 rgb = float3(nebulaColor.rgb) + tpdfDither(position) * (0.4f / 255.0f);
  return half4(half3(clamp(rgb, 0.0f, 1.0f) * alpha), half(alpha));
}

/// Your sky's atmospheric twilight dome, curved horizon airglow, and volumetric Milky Way band with
/// dark dust absorption rifts.
[[stitchable]] half4 duskYourSky(
  float2 position, half4 color, float2 size, float glowReach, float atmosphereFadeIn,
  float2 tilt, float ditherStrength, half4 stop0, half4 stop1, half4 stop2, half4 stop3,
  half4 glowColor, half4 dustColor
) {
  float2 uv = position / max(size, float2(1.0f));
  float3 c0 = float3(stop0.rgb);
  float3 c1 = float3(stop1.rgb);
  float3 c2 = float3(stop2.rgb);
  float3 c3 = float3(stop3.rgb);

  float3 rgb;
  if (uv.y < 0.42f) {
    rgb = mix(c0, c1, ease(0.0f, 0.42f, uv.y));
  } else if (uv.y < 0.74f) {
    rgb = mix(c1, c2, ease(0.42f, 0.74f, uv.y));
  } else {
    rgb = mix(c2, c3, ease(0.74f, 1.0f, uv.y));
  }

  // Curved twilight horizon glow dome plus soft airglow rim near the ridges.
  float2 domeCenter = float2(0.5f + tilt.x * 0.06f, 1.04f);
  float2 dd = (uv - domeCenter) / float2(0.86f, max(0.18f, glowReach));
  float dome = pow(max(0.0f, 1.0f - length(dd)), 1.65f);
  float rim = exp(-pow((1.0f - uv.y) / 0.14f, 2.0f)) * (0.65f + 0.35f * exp(-pow((uv.x - 0.5f) / 0.55f, 2.0f)));
  rgb += float3(glowColor.rgb) * (dome + rim * 0.22f);

  // Volumetric Milky Way band faded smoothly from the top edge so overscroll has no seam.
  if (atmosphereFadeIn >= 0.0f) {
    float fadeTop = atmosphereFadeIn > 0.5f
      ? ease(0.0f, min(1.0f, atmosphereFadeIn / max(size.y, 1.0f)), uv.y)
      : 1.0f;
    float2 a = float2(0.06f, 0.80f);
    float2 b = float2(0.94f, 0.12f);
    float2 ab = b - a;
    float along = clamp(dot(uv - a, ab) / max(dot(ab, ab), 1e-4f), 0.0f, 1.0f);
    float dist = length(uv - (a + ab * along));
    float2 mp = uv * float2(4.5f, 3.6f) + float2(tilt.x * 0.04f, tilt.y * 0.02f);
    float2 mwarp = float2(fbm(mp), fbm(mp + float2(3.7f, 7.1f)));
    float cloud = fbm(mp * 1.15f + mwarp * 0.85f);
    float rift = fbm(mp * 1.9f + float2(8.3f, 2.1f) + mwarp * 0.4f);
    float band = exp(-pow(dist / 0.16f, 2.0f));
    float core = exp(-pow(dist / 0.065f, 2.0f));
    float absorb = 1.0f - 0.52f * ease(0.46f, 0.78f, rift);
    float mw = (band * 0.12f + core * 0.11f) * (0.45f + 0.75f * cloud) * absorb * fadeTop;
    rgb += float3(dustColor.rgb) * mw;
  }

  rgb += tpdfDither(position) * (ditherStrength / 255.0f) * ease(0.0f, 0.02f, uv.y);
  return half4(half3(clamp(rgb, 0.0f, 1.0f)) * color.a, color.a);
}

/// Physically-inspired lunar disc with Lommel-Seeliger regolith shading, subtle procedural maria,
/// feathered terminator, earthshine, and multi-zone atmospheric corona.
[[stitchable]] half4 duskMoon(
  float2 position, half4 color, float2 size, float radius, float terminator,
  float litOnRight, float fraction, half4 moonColor
) {
  float rad = max(radius, 1.0f);
  float2 p = (position - size * 0.5f) / rad;
  float r = length(p);
  float maxR = (min(size.x, size.y) * 0.5f) / rad;
  float edgeFade = 1.0f - ease(maxR * 0.72f, maxR, r);

  float side = litOnRight > 0.5f ? 1.0f : -1.0f;
  float cosP = clamp(terminator, -1.0f, 1.0f);
  float sinP = sqrt(max(0.0f, 1.0f - cosP * cosP));
  float3 L = normalize(float3(side * sinP, -0.10f, -cosP));

  float litBias = 0.65f + 0.35f * ease(-0.5f, 0.85f, dot(normalize(p + float2(1e-5f)), L.xy));
  float corona = (exp(-max(0.0f, r - 1.0f) * 1.75f) * (0.055f + 0.12f * fraction)
    + exp(-max(0.0f, r - 1.0f) * 0.72f) * (0.018f + 0.035f * fraction)) * edgeFade * litBias;
  float3 mc = float3(moonColor.rgb);

  if (r >= 1.02f) {
    float a = clamp(corona, 0.0f, 1.0f);
    float d = tpdfDither(position) * (0.45f / 255.0f);
    return half4(half3(clamp(mc + d, 0.0f, 1.0f) * a), half(a));
  }

  float aa = 1.0f - ease(1.0f - 1.3f / rad, 1.015f, r);
  float z = sqrt(max(0.0f, 1.0f - min(1.0f, dot(p, p))));
  float3 n = float3(p.x, p.y, z);

  float rawDot = dot(n, L);
  float ndotl = max(0.0f, rawDot);
  float ndotv = max(0.08f, n.z);
  float ls = ndotl / max(ndotl + ndotv * 0.55f, 1e-3f);
  float term = ease(-0.08f, 0.14f, rawDot);

  // Subtle lunar maria basins on the sphere surface.
  float maria = ease(0.38f, 0.72f, fbm(n.xy * 2.4f + float2(1.3f, -0.7f)));
  float albedo = 1.0f - 0.14f * maria;
  float earthshine = 0.11f * (1.0f - 0.15f * maria);
  float lit = mix(earthshine, (0.30f + 0.78f * ls) * albedo, term);
  float rimGlint = pow(max(0.0f, 1.0f - n.z), 3.2f) * term * 0.10f;

  float discLight = clamp(lit + rimGlint, 0.0f, 1.0f);
  float discAlpha = 0.14f + 0.86f * term;
  float outAlpha = clamp(mix(corona, max(corona, discAlpha), aa), 0.0f, 1.0f);
  float3 outRgb = mix(mc, mc * discLight, aa);
  float d = tpdfDither(position) * (0.4f / 255.0f);
  return half4(half3(clamp(outRgb + d, 0.0f, 1.0f) * outAlpha), half(outAlpha));
}

/// Dawn's sunrise shader following a Planckian-inspired crimson-to-daylight curve with a curved
/// solar horizon corona and zero-banding TPDF dithering.
[[stitchable]] half4 duskDawn(
  float2 position, half4 color, float2 size, float progress, float wash, float warmth,
  float reduceMotion
) {
  float2 uv = position / max(size, float2(1.0f));
  float p = clamp(progress, 0.0f, 1.0f);
  float w = clamp(warmth, 0.0f, 1.0f);

  float3 c0 = float3(0.32f, 0.055f, 0.025f);
  float3 c1 = float3(0.62f, 0.16f, 0.06f);
  float3 c2 = float3(0.91f, 0.54f, 0.17f);
  float3 c3 = float3(1.00f, 0.922f, 0.800f);

  float3 baseColor;
  if (w < 0.35f) {
    baseColor = mix(c0, c1, w / 0.35f);
  } else if (w < 0.70f) {
    baseColor = mix(c1, c2, (w - 0.35f) / 0.35f);
  } else {
    baseColor = mix(c2, c3, (w - 0.70f) / 0.30f);
  }

  float3 rgb;
  if (reduceMotion > 0.5f) {
    rgb = baseColor * p;
  } else {
    float vertical = 1.0f - ease(0.0f, p * 1.18f + 0.06f, 1.0f - uv.y);
    float2 sunCenter = float2(0.5f, 1.18f - p * 0.44f);
    float2 sd = (uv - sunCenter) / float2(0.78f, max(0.28f, 0.45f + p * 0.55f));
    float corona = exp(-dot(sd, sd) * 2.1f) * clamp(p * 1.4f, 0.0f, 1.0f);

    float3 zenithTint = mix(c0 * 0.75f, baseColor, ease(0.25f, 0.95f, w));
    float3 sky = mix(zenithTint * clamp(wash, 0.0f, 1.0f), baseColor, vertical);
    float3 warmCore = mix(baseColor, c3, 0.28f * (1.0f - p * 0.5f));
    rgb = mix(sky, warmCore, clamp(corona * 0.55f, 0.0f, 1.0f));
    rgb = mix(rgb, baseColor, ease(0.78f, 1.0f, p));
  }

  float ditherMask = ease(0.0f, 0.015f, max(rgb.r, max(rgb.g, rgb.b)));
  rgb += tpdfDither(position) * (1.35f / 255.0f) * ditherMask;
  return half4(half3(clamp(rgb, 0.0f, 1.0f)) * color.a, color.a);
}

/// Imperceptibly fine archival paper cellulose grain for sunlit Light mode surfaces.
[[stitchable]] half4 duskPaperGrain(float2 position, half4 color, float strength) {
  if (color.a <= 0.0h) {
    return color;
  }
  float a = float(color.a);
  float n = (ign(position) - 0.5f) * strength * a;
  float3 rgb = clamp(float3(color.rgb) + n, 0.0f, a);
  return half4(half3(rgb), color.a);
}
