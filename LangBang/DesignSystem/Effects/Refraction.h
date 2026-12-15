#pragma once
#include <metal_stdlib>

namespace frost {
using namespace metal;

// A curved strip of light behind the same vertical lenses as the swipe. On small
// surfaces the light source is analytic, so no blurred copy of the screen is needed.
inline float3 light(float2 uv, float panes, float crest, float power) {
    float wave = uv.y - crest + 0.105 * sin(5.0 * uv.x + 3.2 * crest);
    float focus = exp(-wave * wave * 19.0);
    float rib = fract(uv.x * panes + 0.38 * focus + 0.32 * crest) - 0.5;
    float bend = sin(4.2 * rib);
    float sampleY = wave + 0.055 * bend;
    float3 ray = sampleY + float3(0.087, 0.0, -0.087) * (0.5 + abs(bend));
    float3 split = exp(-ray * ray * 24.0);
    float filament = 0.5 + 0.5 * cos(31.0 * uv.x + 6.0 * crest + wave * 2.0);
    float3 tint = mix(float3(0.12, 0.46, 1.0), float3(1.0, 0.30, 0.12),
                      smoothstep(-0.35, 0.35, rib));
    float seam = smoothstep(0.38, 0.5, abs(rib));
    float3 radiance = (0.48 + 0.52 * filament) * (0.23 + focus) * tint
                    + split * (0.85 + 1.65 * filament) + seam * (0.08 + focus * 0.26);
    return 1.0 - exp(-power * radiance);
}
}
