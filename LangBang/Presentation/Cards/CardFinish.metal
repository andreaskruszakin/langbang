#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// A word card's finish, drawn on its flat face by `CardFinish.swift` (CARDS.md, "Foil and blur";
// the research is Docs/langbang/research/card-foil-shaders.md). Each function is a colour effect: it
// sees one pixel of the face, premultiplied, and returns it with the finish in. `size` is the face in
// points, `tilt` is -1...1 per axis, `strength` 0...1. Every one lays the paper's grain first.
//
// The bands run on the mock's 115 degree diagonal, so the shader and the CSS it replaced agree on
// where the light lies.

namespace cardfinish {

// A stable pseudo-random number in 0...1 for a whole-number cell.
inline float hash(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

// Brightness of the straight colour, Rec. 709 weights.
inline float luma(float3 rgb) { return dot(rgb, float3(0.2126, 0.7152, 0.0722)); }

// Where a point sits along the 115 degree diagonal, in card widths, with 0 through the light. Tilt
// slides the light the other way, as a lamp's reflection does.
inline float along(float2 position, float2 size, float2 tilt, float reach) {
    float2 uv = position / size.x;
    float2 centre = float2(0.5, 0.5 * size.y / size.x) - tilt * reach;
    return dot(uv - centre, float2(0.906, 0.423));
}

inline float band(float d, float width) { return exp(-d * d / (width * width)); }

// Paper grain: a little darker here and there, about 4% at most, two cells a point.
inline float3 grain(float2 position, float3 rgb) {
    return rgb * (1.0 - 0.038 * hash(floor(position * 2.0)));
}

// Straight colour in, premultiplied out.
inline half4 finish(float3 rgb, half4 color) {
    float a = float(color.a);
    return half4(half3(clamp(rgb, 0.0, 1.0) * a), color.a);
}

inline float3 straight(half4 color) { return float3(color.rgb) / max(float(color.a), 0.001); }

}

// Common: the paper and its grain, nothing more.
[[ stitchable ]] half4 cardPaper(float2 position, half4 color, float2 size, float2 tilt, float strength) {
    if (color.a < 0.004h) { return color; }
    return cardfinish::finish(cardfinish::grain(position, cardfinish::straight(color)), color);
}

// Rare: a faint red and blue-gray band on the paper, and a white band that brightens the ink and the
// red frame as it crosses them.
[[ stitchable ]] half4 sheen(float2 position, half4 color, float2 size, float2 tilt, float strength) {
    if (color.a < 0.004h) { return color; }
    float3 rgb = cardfinish::grain(position, cardfinish::straight(color));
    float d = cardfinish::along(position, size, tilt, 0.3);
    // The tinted shadow either side of the light, multiplied into the paper.
    float3 red = mix(float3(1.0), float3(0.90, 0.06, 0.12), 0.11 * cardfinish::band(d + 0.08, 0.09));
    float3 blue = mix(float3(1.0), float3(0.24, 0.27, 0.43), 0.09 * cardfinish::band(d - 0.14, 0.1));
    rgb *= mix(float3(1.0), red * blue, strength);
    // Soft light from white lifts the middle tones toward their square root and leaves paper and
    // black ink alone, the way lacquer catches a lamp.
    float lit = cardfinish::band(d, 0.06) * strength;
    rgb = mix(rgb, sqrt(rgb), lit);
    return cardfinish::finish(rgb, color);
}

// Epic: one band of pastel rainbow crosses the paper as the card tilts. The ink stays ink, so the word
// reads at every angle.
[[ stitchable ]] half4 holo(float2 position, half4 color, float2 size, float2 tilt, float strength) {
    if (color.a < 0.004h) { return color; }
    float3 rgb = cardfinish::grain(position, cardfinish::straight(color));
    float d = cardfinish::along(position, size, tilt, 0.35);
    // Pink, lilac, sky, mint and butter across the band, as the mock's stops lay them.
    float t = clamp(d / 0.34 + 0.5, 0.0, 1.0);
    float3 rainbow = 0.5 + 0.5 * cos(6.2831853 * (t * 0.85 + float3(0.0, 0.33, 0.67)));
    float3 pastel = mix(rainbow, float3(1.0), 0.72);
    float paper = smoothstep(0.55, 0.92, cardfinish::luma(rgb));
    float amount = paper * strength * smoothstep(0.5, 0.36, abs(d / 0.34));
    rgb *= mix(float3(1.0), pastel, amount);
    // A thin white band follows across the ink and the frame.
    float lit = cardfinish::band(d - 0.02, 0.05) * strength * 0.7;
    rgb = mix(rgb, sqrt(rgb), lit);
    return cardfinish::finish(rgb, color);
}

// Legendary: a black card printed in gold. Everything white on it prints through a gold gradient,
// brushed so its highlight stretches along the diagonal, with scattered glitter that flashes as the
// tilt turns toward it, and a soft glare.
[[ stitchable ]] half4 goldFoil(float2 position, half4 color, float2 size, float2 tilt, float strength) {
    if (color.a < 0.004h) { return color; }
    float3 rgb = cardfinish::straight(color);
    float d = cardfinish::along(position, size, tilt, 0.4);
    // The mock's gold stops along the diagonal, bronze to pale cream and back.
    float t = fract(d * 0.9 + 0.5);
    float3 bronze = float3(0.690, 0.541, 0.173), gold = float3(0.953, 0.812, 0.388), cream = float3(1.0, 0.953, 0.769);
    float3 metal = t < 0.28 ? mix(bronze, gold, t / 0.28)
        : t < 0.44 ? mix(gold, cream, (t - 0.28) / 0.16)
        : t < 0.6 ? mix(cream, float3(0.851, 0.690, 0.235), (t - 0.44) / 0.16)
        : t < 0.8 ? mix(float3(0.851, 0.690, 0.235), bronze, (t - 0.6) / 0.2)
        : mix(bronze, gold, (t - 0.8) / 0.2);
    // The grain of brushed foil: each hairline row a little brighter or darker.
    metal *= 0.9 + 0.1 * cardfinish::hash(float2(3.0, floor(position.y * 1.4)));
    // Multiply: white prints as gold, black stays black.
    float3 printed = rgb * mix(float3(1.0), metal, strength);
    // Glitter: one 6 point cell in nine holds a fleck that flashes when the tilt points its way.
    float2 cell = floor(position / 6.0);
    float angle = cardfinish::hash(cell) * 6.2831853;
    float2 lean = tilt + float2(0.25, -0.2);
    float facing = max(dot(normalize(lean), float2(cos(angle), sin(angle))), 0.0);
    float2 inCell = fract(position / 6.0) - 0.5;
    float fleck = step(0.89, cardfinish::hash(cell + 17.0)) * smoothstep(0.2, 0.0, length(inCell))
        * pow(facing, 6.0);
    // A soft glare where the light lands.
    float2 uv = position / size.x;
    float2 spot = float2(0.5, 0.5 * size.y / size.x) - tilt * 0.2;
    float glare = exp(-dot(uv - spot, uv - spot) / 0.12) * 0.24;
    float3 screen = float3(1.0, 0.925, 0.667) * (fleck * 0.9 + glare) * strength;
    printed = 1.0 - (1.0 - printed) * (1.0 - screen);
    return cardfinish::finish(printed, color);
}
