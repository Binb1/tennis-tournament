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

/// The opening and the welcome screen, as the website's home page (crowd.ts): everyone jumps up, from the court to the last row; then,
/// every seven seconds, a part of the stands. Cameras flash in those moments. `size`: in points; `time`: since the first one.
[[ stitchable ]] half4 cheering(float2 position, half4 sitting, texture2d<half> crowd, float2 size, float time) {
    float2 at = position / size;
    if (time <= 0 || any(at < 0) || any(at >= 1)) return sitting;
    float moment = floor(time / 7), since = time - 7 * moment;
    float2 heart = moment == 0 ? size / 2 : size * (0.2 + 0.6 * float2(luck(float2(moment, 1)), luck(float2(moment, 2))));
    float reach = moment == 0 ? 1e4 : 0.45 * size.x;
    uint2 pixels = uint2(crowd.get_width(), crowd.get_height() / 2);

    half4 color = sitting;
    float3 seat = float3(crowd.read(uint2(at * float2(pixels)) + uint2(0, pixels.y)).rgb);
    if (seat.b >= 0.1) {
        // It spreads, each one a little late, and each one stays up as long as they like.
        float who = luck(float2(seat.r, floor(seat.g * 64))), far = distance(position, heart);
        float t = since - far / 900 - 0.35 * luck(float2(who, 7)), stay = 1.4 + 1.1 * luck(float2(who, 3));
        float up = step(luck(float2(who, moment)), 0.88 * (1 - smoothstep(0.45, 1, far / reach))) * smoothstep(0, 0.16, t) * (1 - smoothstep(stay, stay + 0.5, t));
        float jump = up * abs(sin(t * (7 + 2 * who)));
        constexpr sampler smooth(filter::linear);
        half4 stood = crowd.sample(smooth, float2(at.x, min(0.999, at.y + 0.003 * jump) / 2));
        color = mix(sitting, half4(stood.rgb * half(1 + 0.15 * up), sitting.a), half(up));
    }

    // One camera in each square of the stands, at its own time.
    float light = 0;
    float2 square = floor(position / 30);
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
        float2 here = square + float2(x, y), dice = here + 31 * moment;
        if (luck(dice + 0.5) > 0.6) continue;
        float2 place = 30 * (here + float2(luck(dice + 1.5), luck(dice + 2.5))), seen = place / size;
        float far = distance(place, heart), t = since - far / 900 - 0.1 - 2 * luck(dice + 3.5);
        if (t < 0 || t > 0.5 || far > reach || any(seen < 0) || any(seen >= 1)) continue;
        if (crowd.read(uint2(seen * float2(pixels)) + uint2(0, pixels.y)).b < 0.1h) continue;
        // At once, then it dies in a third of a second.
        float2 p = (position - place) / (14 + 14 * luck(dice + 4.5));
        float d = length(p);
        float rays = exp(-abs(p.y) * 60) * exp(-abs(p.x) * 5) + 0.6 * exp(-abs(p.x) * 60) * exp(-abs(p.y) * 6);
        light += (2 * exp(-d * d * 220) + 0.6 * exp(-d * 7) + 0.8 * rays) * (1 - smoothstep(0.6, 1, d)) * smoothstep(0, 0.02, t) * exp(-9 * t);
    }
    return min(1, color + half4(0.94, 0.97, 1, 1) * half(min(1.0, light)));
}
