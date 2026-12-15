#include <SwiftUI/SwiftUI_Metal.h>
#include "Refraction.h"
using namespace metal;

// One continuous lens. The sticker's two edge colours fall away into a pale face.
// Only the passing highlight splits into rays, so a long fill never grows RGB stripes.
static float3 railLight(float x, float y, float phase, float3 warm, float3 cool) {
    float bevel = sin(y * M_PI_F);
    float2 edge = float2(x, 1.0 - x);
    float2 tint = 0.65 * exp(-edge * edge * 28.0);
    float3 glass = mix(float3(0.96, 0.96, 0.98), warm, tint.x);
    glass = mix(glass, cool, tint.y);
    float centre = x - 0.51;
    glass *= 0.97 + 0.05 * bevel - 0.10 * exp(-centre * centre * 48.0);
    float3 ray = x - mix(-0.5, 1.5, phase) + 0.025 * bevel + float3(0.045, 0, -0.045);
    return mix(glass, float3(1), exp(-ray * ray * 34.0));
}

[[ stitchable ]] half4 frostRail(float2 position, float4 bounds, float fraction, float phase,
                               float margin, half4 warm, half4 cool) {
    float2 size = max(float2(1.0), bounds.zw - float2(0, 2 * margin));
    float2 p = position - bounds.xy - float2(0, margin);
    float2 uv = saturate(p / size);
    float width = size.x * fraction;
    float x = saturate(uv.x / max(fraction, 0.001));
    float3 glass = railLight(x, uv.y, phase, float3(warm.rgb), float3(cool.rgb));
    float r = size.y * 0.5;
    float end = 1.0 - smoothstep(r - 0.2, r + 0.2, length(float2(max(0.0, p.x - width + r), p.y - r)));
    float4 base = mix(float4(0.18), float4(glass, 1.0), end * step(0.001, fraction));
    float2 cap = float2(max(0.0, abs(p.x - size.x * 0.5) - size.x * 0.5 + r), p.y - r);
    float distance = length(cap) - r;
    float edge = smoothstep(-0.2, 0.2, distance);
    float halo = 0.16 * (1.0 - smoothstep(0.0, margin, distance)) *
                 (1.0 - smoothstep(width - r, width, p.x)) * step(0.001, fraction);
    return half4(mix(base, float4(glass, 1) * halo, edge));
}

// The sheet catches a narrow band from the same lenses as the sticker glass.
[[ stitchable ]] half4 progressGlass(float2 position, float4 bounds, float phase) {
    float2 uv = (position - bounds.xy) / bounds.zw;
    float crest = mix(0.76, 0.16, phase);
    float3 glass = frost::light(uv, 16, crest, 1.5);
    float fade = (1.0 - smoothstep(0.0, 0.9, uv.y)) * (0.16 + 0.28 * abs(2 * uv.x - 1));
    return half4(half3(glass * fade), 1);
}

// Colour the actual die cut, preserving its alpha and leaving the glyph above it sharp.
[[ stitchable ]] half4 frostFace(float2 position, half4 pixel, float4 bounds, float phase) {
    float2 uv = (position - bounds.xy) / max(bounds.zw, float2(1));
    float panes = clamp(bounds.z / 11.0, 5.0, 16.0);
    float3 light = frost::light(uv, panes, 0.48, 1.5);
    float3 glass = mix(float3(pixel.rgb), light * float(pixel.a), 0.53);
    float sweep = uv.x + 0.14 * uv.y - mix(-0.32, 1.46, saturate(phase));
    glass += light * exp(-sweep * sweep * 26.0) * 0.74 * float(pixel.a);
    return half4(min(half3(glass), pixel.aaa), pixel.a);
}

// A single pass over all the flying silhouettes. Their tails and opposite-colour
// edges are samples of the original bars and dots, not a second set of particles.
[[ stitchable ]] half4 frostFragments(float2 p, SwiftUI::Layer layer, float phase, float scale, float inverted) {
    float2 local = p / scale;
    float rib = fract(local.x / 7.0 + 0.25 * sin(local.y * 0.09 + phase * 5.0)) - 0.5;
    float2 bend = float2(2.0 * sin(rib * 4.2), 2.2 * rib) * (1.0 - phase) * scale;
    float2 q = p + bend;
    float split = (0.85 + 1.2 * (1 - phase)) * scale;
    float3 rays = float3(0);
    for (int i = -2; i <= 2; ++i) {
        float2 at = q + float2(0, float(i) * (2.0 - phase) * scale);
        float w = i == 0 ? 0.46 : (abs(i) == 1 ? 0.19 : 0.08);
        rays += w * float3(layer.sample(at + float2(split, 0)).a, layer.sample(at).a,
                           layer.sample(at - float2(split, 0)).a);
    }
    float3 rgb = saturate(rays + float3(0.06, 0.23, 0.03) * (rays.r + rays.b));
    float alpha = max(max(rgb.r, rgb.g), rgb.b);
    // The selected star sits on white. Invert the ink inside its premultiplied alpha.
    return half4(float4(mix(rgb, alpha - rgb, inverted), alpha));
}
