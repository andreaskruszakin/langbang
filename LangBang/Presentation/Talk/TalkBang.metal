#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The talking bang: the icon's two glass bangs (! and ¡ pressed together) drawn from a signed
// distance field, so the shape can squash, stretch and open its dot without a texture.
//
// Everything is worked out in the icon's own 1024 space (`Docs/langbang/icon/bangs-picked-2026-12-08.svg`),
// with the origin moved to its centre and y pointing down, so the numbers below are the SVG's.
// `TalkBang.swift` passes the character's state; this file only draws it.

namespace talkbang {

float2 rot(float2 p, float degrees) {
    float a = degrees * M_PI_F / 180.0;
    float c = cos(a), s = sin(a);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

// iq's trapezoid: half width r1 where y < 0 (the top), r2 where y > 0, half height he.
float trapezoid(float2 p, float r1, float r2, float he) {
    float2 k1 = float2(r2, he);
    float2 k2 = float2(r2 - r1, 2.0 * he);
    p.x = abs(p.x);
    float2 ca = float2(p.x - min(p.x, p.y < 0.0 ? r1 : r2), abs(p.y) - he);
    float2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / dot(k2, k2), 0.0, 1.0);
    float s = (cb.x < 0.0 && ca.y < 0.0) ? -1.0 : 1.0;
    return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
}

// A close approximation of the distance to an ellipse with radii r.
float ellipse(float2 p, float2 r) {
    float k0 = length(p / r);
    float k1 = max(length(p / (r * r)), 1e-4);
    return k0 * (k0 - 1.0) / k1;
}

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

// One bang in its own SVG coordinates. The bar is the SVG's tapered sides (half width 70 at
// y 250, 30 at y 630) cut by the circle through its dome (top at y 216), with every corner rounded
// by `corner`, so the field has no creases for the bevel to show. The dot sits under it at y 766;
// `dotRadius` and `dotShift` stretch and move it.
struct Bang { float d; float bar; float dot; };

Bang bang(float2 s, float2 dotRadius, float dotShift) {
    const float corner = 24;
    // The sides run on past the dome and the foot; the circle and the rounding cut them back.
    float sides = trapezoid(s - float2(436, 430), 75.3 - corner, 26.8 - corner, 230 - corner);
    float dome = min(length(s - float2(436, 305)) - (89 - corner), 305 - s.y);
    float bar = max(sides, dome) - corner;
    float dot = ellipse(s - float2(436, 766 + dotShift), dotRadius);
    return { min(bar, dot), bar, dot };
}

struct Pose {
    float markScale, tilt, separation, stretch, stretch2, nod;
    float2 mouth;
};

struct Hit { float d; int which; float2 local; bool onDot; };

// Undoes the icon's placement for one bang, then applies the character's pose in that bang's own frame.
Hit place(float2 p, Pose pose, int which) {
    // The whole mark: breathing, leaning in and the slow sway.
    float2 q = rot(p, -pose.tilt) / pose.markScale;
    // The icon's frame: rotate(-6) scale(0.92) about the centre.
    q = rot(q, 6) / 0.92;
    // The second bang is the first turned upside down.
    if (which == 1) q = -q;
    // Each bang leans 8 degrees about (436, 512).
    float2 c = float2(436 - 512, 0);
    q = rot(q - c, -8) + c;
    float2 s = q + 512;
    // Pushed apart sideways while it talks, then pulled back together.
    s.x += pose.separation;
    // Squash and stretch about the bar's middle, keeping its area.
    float sy = which == 0 ? pose.stretch : pose.stretch2;
    float2 centre = float2(436, 470);
    s = centre + (s - centre) * float2(sqrt(sy), 1.0 / sy);

    // The ! dot is the mouth: `pose.mouth` scales its width and height per vowel. It grows away
    // from its bar. The ¡ dot nods toward its bar.
    float2 dotRadius = which == 0 ? 64 * pose.mouth : float2(64);
    float dotShift = which == 0 ? 0.25 * (dotRadius.y - 64) : -pose.nod;
    Bang b = bang(s, dotRadius, dotShift);
    float scale = 0.92 * pose.markScale;
    return { b.d * scale, which, s, b.dot < b.bar };
}

Hit nearest(float2 p, Pose pose) {
    Hit a = place(p, pose, 0);
    Hit b = place(p, pose, 1);
    return a.d < b.d ? a : b;
}

float field(float2 p, Pose pose) {
    return min(place(p, pose, 0).d, place(p, pose, 1).d);
}

float hash(float2 p) {
    return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

// The icon's fill: a radial gradient over each piece's box, light at (0.38, 0.32).
half3 iconRed(float t) {
    half3 light = half3(1.0, 0.515, 0.44);   // hsl(8 100% 72%)
    half3 mid = half3(0.883, 0.037, 0.093);  // hsl(356 92% 46%)
    half3 deep = half3(0.228, 0.012, 0.026); // hsl(356 90% 12%)
    return t < 0.55 ? mix(light, mid, half(t / 0.55)) : mix(mid, deep, half((t - 0.55) / 0.45));
}

} // namespace talkbang

using namespace talkbang;

/// Draws the bang over `layer`, which holds what sits behind it (a soft halo), and bends that layer
/// through the glass.
///
/// - size: the view's size in points.
/// - time: seconds since the view appeared, for the idle sway and breathing.
/// - level: loudness of whoever is talking, 0...1, already sprung on the Swift side so it wobbles.
/// - listen, speak: 0...1, how far into the listening or speaking pose the bang is.
/// - heat: how much of the icon's red shows. Low at rest; red belongs to the moments that matter.
/// - motion: 1 normally, 0 under Reduce Motion (the shape holds still, the light still follows).
/// - mouth: the ! dot's width and height as multiples of its rest size, from the vowel Bang is saying.
/// - bend: how far the glass bends what is behind it. Talk uses 14.
/// - through: how much of what is behind shows through the glass, 0...1. Talk uses 0.28.
/// - paper: 0 on Talk's black ground; 1 on paper, where a glow would vanish, so the paper around
///   the glass is tinted toward red instead and nothing fades at the view's edge.
/// - centre, box: where Bang stands in the view and the height of the box he is drawn in, in
///   points. Talk passes the view's middle and height; onboarding's Hello draws him over a wider
///   layer of word pills.
[[ stitchable ]] half4 talkBang(float2 position, SwiftUI::Layer layer, float2 size, float time,
                                float level, float listen, float speak, float heat, float motion,
                                float2 mouth, float bendStrength, float through, float paper,
                                float2 centre, float box) {
    // Points to icon units: the mark (about 630 units tall) fills three quarters of the box,
    // leaving room for the glow and for squash and stretch.
    float unitsPerPoint = 840.0 / box;
    float2 p = (position - centre) * unitsPerPoint;

    float breath = sin(time * 1.5);
    Pose pose;
    pose.markScale = 1 + motion * (breath * 0.012 + listen * 0.045);
    pose.tilt = motion * (sin(time * 0.8) * 1.2 - listen * 3.0);
    pose.separation = motion * speak * level * 26;
    pose.stretch = 1 + motion * speak * level * 0.11;
    pose.stretch2 = 1 + motion * speak * (level * 0.07 + sin(time * 14) * 0.025 * level);
    pose.mouth = 1 + (mouth - 1) * motion;
    pose.nod = motion * listen * (14 + level * 26);

    Hit hit = nearest(p, pose);
    float d = hit.d;
    float aa = unitsPerPoint * 0.6;
    float coverage = smoothstep(aa, -aa, d);

    // Outside: the halo behind, plus a red glow off the glass that brightens with the voice.
    half4 behind = layer.sample(position);
    float glowAmount = exp(-max(d, 0.0) / 45.0) * (0.05 + 0.12 * heat + 0.3 * speak * level);
    half3 glowColor = half3(0.90, 0.06, 0.12);
    // Everything outside the glass fades out before the view's edge, so no box shows.
    float2 edge = min(position, size - position);
    float fade = smoothstep(0.0, 64.0, edge.x) * smoothstep(0.0, 64.0, edge.y);
    half4 onDark = (behind + half4(glowColor * glowAmount, glowAmount)) * half(fade);
    // On paper the glow would add light to a ground that is already light, so it tints instead.
    half4 onLight = half4(mix(behind.rgb, glowColor * behind.a, half(min(glowAmount * 1.6, 0.6))), behind.a);
    half4 outside = mix(onDark, onLight, half(paper));

    if (coverage <= 0.0) return outside;

    // A rounded bevel: height rises from the edge over `bevel` units, so narrow parts read as
    // round rods and the wide top as a domed slab, like the icon.
    float e = unitsPerPoint;
    float2 grad = float2(field(p + float2(e, 0), pose) - field(p - float2(e, 0), pose),
                         field(p + float2(0, e), pose) - field(p - float2(0, e), pose)) / (2 * e);
    float bevel = 26.0;
    float inside = clamp(-d / bevel, 0.0, 1.0);
    float slope = (1 - inside) / max(sqrt(1 - (1 - inside) * (1 - inside)), 0.08);
    float3 n = normalize(float3(grad * slope, 1.0));

    // Refraction: the layer behind bends toward the rim.
    float2 bend = n.xy * bendStrength * (1 - n.z) / max(n.z, 0.2);
    half4 refracted = layer.sample(position - bend);

    // Body colour from the icon's gradient, in the piece's own box. At rest it is dark ruby glass,
    // close to the icon's ground; the icon's full red comes in with `heat`.
    float2 lo = hit.onDot ? float2(372, 702) : float2(366, 205);
    float2 hi = hit.onDot ? float2(500, 830) : float2(506, 664);
    float2 uv = (hit.local - lo) / (hi - lo);
    float t = clamp(length(uv - float2(0.38, 0.32)) / 0.8, 0.0, 1.0);
    half3 body = iconRed(t) * half(0.22 + 0.78 * heat);
    // The voice lights the glass from inside, strongest where it is thickest.
    body += half3(1.0, 0.36, 0.28) * half(speak * level * 0.3 * inside);

    // Glass lets some of what is behind through.
    half3 glass = mix(refracted.rgb, body, half(1 - through));

    // Light from up and to the left, like the icon's gloss.
    float3 light = normalize(float3(-0.55, -0.7, 0.9));
    float2 outward = normalize(grad + 1e-5);
    float facing = dot(outward, normalize(light.xy));

    // Caustic: light that went through gathers on the far side, in warm red.
    float caustic = pow(max(-facing, 0.0), 2.0) * (1 - n.z) * (0.25 + 0.45 * heat);
    glass += half3(1.0, 0.30, 0.22) * half(caustic);

    // Fresnel rim and a thin bright edge on the lit side; the rim brightens while it hears you.
    float rim = pow(1 - n.z, 5.0) * (0.30 + 0.6 * listen * level);
    float edgeLine = exp(d / (2.2 * unitsPerPoint)) * (0.12 + 0.45 * max(facing, 0.0));
    glass += half3(1.0, 0.84, 0.80) * half(rim + edgeLine);

    // Specular: a sharp highlight and a faint broad sheen.
    float3 halfway = normalize(light + float3(0, 0, 1));
    float nh = max(dot(n, halfway), 0.0);
    glass += half3(pow(nh, 60.0) * 0.6 + pow(nh, 8.0) * 0.05);

    // Grain, fixed to the screen's pixels like the icon's.
    float grain = hash(floor(position * 3.0)) - 0.5;
    glass *= half(1 + grain * 0.12);

    half4 inner = half4(clamp(glass, 0.0h, 1.0h), 1.0h);
    return mix(outside, inner, half(coverage));
}
