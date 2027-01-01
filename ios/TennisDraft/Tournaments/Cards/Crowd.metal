#include <SwiftUI/SwiftUI.h>
using namespace metal;

static float luck(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

/// The website's crowd (stands.ts). `crowd`: everyone standing and, under it, the map: red and green say who is there, blue that
/// there is someone.
[[ stitchable ]] half4 standing(float2 position, half4 sitting, texture2d<half> crowd, float2 size, float time) {
    float2 at = position / size;
    if (any(at < 0) || any(at >= 1)) return sitting;
    uint2 pixels = uint2(crowd.get_width(), crowd.get_height() / 2);
    float3 seat = float3(crowd.read(uint2(at * float2(pixels)) + uint2(0, pixels.y)).rgb);
    if (seat.b < 0.1) return sitting;
    float who = luck(float2(seat.r, floor(seat.g * 64)));
    // Each one has a turn of 5 to 9 seconds, and stands in one out of five.
    float length = 5 + 4 * who, turns = time / length + who * 17, turn = fract(turns) * length;
    float up = step(luck(float2(who, floor(turns))), 0.22) * smoothstep(0, 0.5, turn) * (1 - smoothstep(1.6, 2.4, turn));
    up *= smoothstep(0, 1, time); // nobody is already up when it starts
    constexpr sampler smooth(filter::linear);
    half4 stood = crowd.sample(smooth, float2(at.x, (at.y - (1 - up) * 0.002) / 2));
    return mix(sitting, half4(stood.rgb, sitting.a), half(up * up));
}
