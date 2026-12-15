#include <metal_stdlib>
#include <SwiftUI/SwiftUI.h>
using namespace metal;

// The B v5 spill, ported from the web prototype (`Docs/langbang/feed-v2/picker.html`, the `Glass`
// module and `makeSpill`). `Spill.swift` passes the values; this file only draws. Every length is in
// points, the way SwiftUI hands `position` to a layer effect.

namespace spill {

// Straight colour in 0...1 from a premultiplied sample.
inline float3 straight(half4 c) { return float3(c.rgb) / max(float(c.a), 0.001); }

// Reads inside the picture only, as the web's clamp did, so the edges smear the picture and not
// the transparent room around it.
inline half4 tap(SwiftUI::Layer layer, float2 at, float2 size) {
    return layer.sample(clamp(at, float2(0.5), size - 0.5));
}

// The streaks run unevenly: each column's length dips by up to `drip`, on two slow sines so
// neighbouring columns stay close, as `makeSpill` does with its 2px columns.
inline float dripScale(float x, float drip, float seed) {
    float px = x * 2.0;
    return 1.0 - drip * (0.5 + 0.5 * sin(px * 0.061 + seed) * sin(px * 0.017 + seed * 2.3));
}

// The canvas gradient the streaks fade along: 1 at the row, 0.55 halfway, 0 at the end.
inline float fade(float t) {
    return t < 0.5 ? mix(1.0, 0.55, t * 2.0) : mix(0.55, 0.0, (t - 0.5) * 2.0);
}

}

// Light seen through reeded glass while it moves. The width is cut into `ribs` vertical lenses; each
// bends its sample sideways by its offset from the rib's middle times `refract`. 24 samples along y
// over `blur`, weighted in a triangle, make the motion blur. Red is read `disperse` further down the
// blur and blue as far up, and each rib bends them by a little more and a little less, so edges split
// red and blue. `tint` scales that split. A faint light sits on each rib's edge. `p` 0 is the picture
// untouched, 1 the full smear.
[[ stitchable ]] half4 glassSmear(float2 position, SwiftUI::Layer layer, float2 size, float p,
                                  float ribs, float refract, float blur, float disperse, float sheen,
                                  float tint) {
    // A curved front rises through the frame as the finger pulls. Each side
    // of the crest refracts a slightly different part of the original picture.
    float2 uv = position / max(size, float2(1.0));
    float wave = uv.y - (1.12 - p * 1.26) + 0.09 * sin(uv.x * 5.0 + p * 3.2);
    float crest = exp(-wave * wave * 32.0) * smoothstep(0.0, 0.22, p);
    float f = fract(uv.x * max(ribs, 1.0) + crest * 0.38 + p * 0.32);
    float s = ribs > 0.0 ? f - 0.5 : 0.0;
    float frost = min(1.0, p + crest * 0.44);
    float bend = sin(s * 4.2) * 0.5 * refract * frost;
    float d = disperse * frost * (1.0 + abs(s)) * tint;
    float spread = 0.2 * tint;

    float3 c = float3(0.0);
    float alpha = 0.0;
    float total = 0.0;
    for (int i = 0; i < 24; i++) {
        float k = float(i) / 23.0 * 2.0 - 1.0;
        float w = 1.05 - abs(k);
        float dy = k * blur * frost;
        half4 g = spill::tap(layer, position + float2(bend, dy), size);
        half4 r = spill::tap(layer, position + float2(bend * (1.0 + spread), dy + d), size);
        half4 b = spill::tap(layer, position + float2(bend * (1.0 - spread), dy - d), size);
        c += float3(float(r.r), float(g.g), float(b.b)) * w;
        alpha += float(g.a) * w;
        total += w;
    }
    c /= total;
    alpha /= total;

    float edge = ribs > 0.0 ? smoothstep(0.38, 0.5, abs(s)) : 0.0;
    float light = (edge * sheen + (0.5 - abs(s)) * sheen * 0.25 * step(0.5, ribs)) * p;
    float3 fringe = mix(float3(0.12, 0.46, 1.0), float3(1.0, 0.25, 0.10),
                        smoothstep(-0.3, 0.3, s));
    float filaments = 0.5 + 0.5 * cos(uv.x * 31.0 + p * 6.0 + wave * 2.0);
    float3 milk = float3(0.88, 0.91, 0.96) * alpha;
    c = mix(c, milk, 0.13 * p + 0.16 * crest);
    c += (light + crest * (0.07 + 0.13 * filaments) + fringe * tint *
          (0.09 * p + 0.48 * crest) * (0.35 + 0.65 * filaments)) * alpha;
    return half4(half3(clamp(c, 0.0, 1.0)), half(alpha));
}

// The word's spill. The layer is the word with `length` of empty room under it. Under the row
// `row` of the way down the word (`textHeight` tall), each column reads that row and runs it down,
// fading: red where a stroke starts to the right, blue where one ended to the left, so each stroke
// leaves a red and a blue streak and the glyphs' insides leave none. Nine taps across soften them.
// The word itself gets a thin red and blue edge. `run` is 0...1 of `length`; `tint` scales every red
// and blue.
[[ stitchable ]] half4 wordSpill(float2 position, SwiftUI::Layer layer, float textHeight, float length,
                                 float run, float row, float drip, float seed, float tint,
                                 half4 red, half4 blue) {
    half4 here = layer.sample(position);
    float a0 = float(here.a);

    // The thin edge on the word, outside its strokes only.
    float eL = float(layer.sample(position + float2(-1.4, 0.0)).a);
    float eR = float(layer.sample(position + float2(1.4, 0.0)).a);
    float redEdge = clamp(eR - a0, 0.0, 1.0) * tint;
    float blueEdge = clamp(eL - a0, 0.0, 1.0) * tint;

    // The streak under the word.
    float y0 = textHeight * row;
    float reach = length * run * spill::dripScale(position.x, drip, seed);
    float streakR = 0.0;
    float streakB = 0.0;
    if (position.y > y0 && reach > 0.5) {
        float t = (position.y - y0) / reach;
        if (t < 1.0) {
            // Blur the two edges together as they travel. The middle of a broad stroke stays dark.
            float width = mix(0.7, 1.6, smoothstep(0.0, 0.8, t));
            float weights[9] = { 0.016, 0.054, 0.12, 0.195, 0.23, 0.195, 0.12, 0.054, 0.016 };
            for (int i = 0; i < 9; i++) {
                float x = position.x + float(i - 4) * width;
                float m = float(layer.sample(float2(x, y0)).a);
                float l = float(layer.sample(float2(x - 3.0, y0)).a);
                float r = float(layer.sample(float2(x + 3.0, y0)).a);
                streakR += clamp(r - m, 0.0, 1.0) * weights[i];
                streakB += clamp(l - m, 0.0, 1.0) * weights[i];
            }
            float k = spill::fade(t) * tint * smoothstep(0.0, 0.12, t);
            streakR *= k;
            streakB *= k;
        }
    }

    // Red and blue light added under the word: premultiplied, so each adds colour and coverage.
    float3 straightRed = spill::straight(red);
    float3 straightBlue = spill::straight(blue);
    float rA = max(redEdge, streakR);
    float bA = max(blueEdge, streakB);
    // A soft white core links the two colours where they meet, as on the edge of the mark.
    float3 under = mix(straightRed * rA + straightBlue * bA, float3(rA + bA),
                       0.38 * smoothstep(0.0, 0.65, rA + bA));
    float underA = clamp(rA + bA, 0.0, 1.0);

    // The word on top of its spill.
    float3 rgb = float3(here.rgb) + under * (1.0 - a0);
    float a = a0 + underA * (1.0 - a0);
    return half4(half3(clamp(rgb, 0.0, 1.0)), half(clamp(a, 0.0, 1.0)));
}
