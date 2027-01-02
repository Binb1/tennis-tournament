#include <metal_stdlib>
using namespace metal;

// The stadium of the opening and of the welcome screen (UprightStadium.swift), seen from straight above, in metres: x across the court,
// y along it, z up. What is higher is drawn over what is lower. Every one in the crowd is one small picture, and jumps alone.

struct Look {
    float4 camera; // x, y, height
    float4 turn;   // cos, sin, lens, width of the picture for its height
    float4 shift;  // x, y of the middle; time; half of the height, in points
    float4 pit;    // the court and its surround: half of its length, of its width, the cut of its corners
    float4 rim;    // the same of the last row, for the shadow on the ground around
    float4 cheer;  // since when; the centre of it x, y; how far
    float4 crowd;  // who stands up, who flashes, the size of a flash in points, the number of this moment
    float4 light;  // of the court, of the night; the dust on the lines; the court loses what is not a line
    float4 wall, around, warm, cool;
    float4 lines;  // of the doubles, of the singles, of the frame; how much the frame is the logo's
    float4 frame;  // half of its width, of its length, its stroke, half of the net
    float4 net;    // its stroke, how much it is there
};

static float luck(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

/// How far outside of a rectangle with cut corners.
static float outside(float2 p, float3 o) {
    float2 q = abs(p);
    return max(max(q.x - o.y, q.y - o.x), (q.x + q.y - (o.x + o.y - o.z)) * 0.7071);
}

static float4 see(float3 p, constant Look &look) {
    float2 r = p.xy - look.camera.xy;
    r = float2(r.x * look.turn.x + r.y * look.turn.y, r.y * look.turn.x - r.x * look.turn.y);
    float away = look.camera.z - p.z;
    return float4(r.x * look.turn.z / look.turn.w + look.shift.x * away, r.y * look.turn.z + look.shift.y * away, away - 1.2, away);
}

/// The court shines on the first rows, warm; the last ones are in the blue of the night.
static float3 glow(float3 p, constant Look &look) {
    float from = max(outside(p.xy, look.pit.xyz), 0.0), far = from / 30;
    float3 color = mix(look.warm.rgb, look.cool.rgb, smoothstep(0.05, 0.9, far));
    return color * (0.46 + 0.62 / (1 + 4 * far * far) + 0.6 * look.light.x * exp(-from / 8)) + look.light.y * float3(0.55, 0.7, 1);
}

static float2 corner(uint i) { return float2(i & 1, i >> 1) - 0.5; }

// MARK: - The ground

struct Ground { float4 at [[position]]; float2 q; };

vertex Ground groundPlace(uint i [[vertex_id]], constant Look &look [[buffer(0)]], constant float2 &size [[buffer(1)]]) {
    float2 q = corner(i) * size;
    return { see(float3(q, 0), look), q };
}

static float bar(float2 p, float2 x, float2 y, float width, float pixel) {
    float2 d = max(float2(x.x, y.x) - p, p - float2(x.y, y.y));
    return saturate(0.5 - (max(d.x, d.y) - width / 2) / pixel);
}

/// The court is a picture without its lines: they are drawn here, always sharp, and become the frame of the logo; the net becomes its bar.
fragment float4 groundColor(Ground in [[stage_in]], constant Look &look [[buffer(0)]], texture2d<float> court [[texture(0)]]) {
    constexpr sampler s(filter::linear, mip_filter::linear, max_anisotropy(4), address::repeat);
    float edge = outside(in.q, look.pit.xyz);
    if (edge > 0.05) discard_fragment();
    // The court is drawn larger than it is, as on the cards.
    float2 p = in.q / 1.45, far = abs(p);
    float pixel = max(fwidth(p.x), fwidth(p.y)), logo = look.lines.w, soft = 1 - look.light.w;
    float3 c = court.sample(s, float2(p.x / 20.4 + 0.5, 0.5 - p.y / 36.6)).rgb;
    float width = max(0.07, 0.9 * pixel), dusty = 1 - look.light.z * court.sample(s, p * 0.21).g;
    c *= 1 - look.net.y * 0.42 * pow(max(0.0, 1 - abs(p.y - 0.12) / 0.85), 1.5) * step(far.x, 6.3) * soft; // the shadow of the net
    float doubles = max(bar(far, float2(5.485), float2(0, 11.885), width, pixel), bar(far, float2(0, 5.485), float2(11.885), width * 1.3, pixel));
    float singles = max3(bar(far, float2(0, 4.115), float2(6.4), width, pixel), bar(far, float2(0), float2(0, 6.4), width, pixel), bar(far, float2(0), float2(11.5, 11.885), width, pixel));
    float frame = max(bar(far, float2(look.frame.x), float2(0, look.frame.y), look.frame.z, pixel), bar(far, float2(0, look.frame.x), float2(look.frame.y), look.frame.z, pixel));
    float line = max3(doubles * look.lines.x, singles * look.lines.y, frame * look.lines.z);
    c = mix(c, float3(0.97, 0.97, 0.95) * (1 + 0.12 * logo), line * mix(dusty, 1.0, logo));
    float hem = bar(far, float2(0, look.frame.w), float2(0), look.net.x + 0.13, pixel) * look.net.y;
    float band = bar(far, float2(0, look.frame.w), float2(0), max(look.net.x, 1.4 * pixel), pixel) * look.net.y;
    c = mix(mix(c, float3(0.05, 0.07, 0.09), hem * 0.6 * (1 - logo)), float3(0.98), band);
    c = mix(c, float3(0.93), saturate(0.5 - (length(float2(far.x - 6.4, p.y)) - 0.11) / pixel) * look.net.y * soft); // its posts
    // The chair of the umpire and the two benches.
    float2 b = float2(p.x + 7.75, far.y);
    float seats = max(bar(b, float2(-0.22, 0.22), float2(1.35, 2.85), 0.1, pixel), bar(b, float2(-0.3, 0.3), float2(0, 0.34), 0.1, pixel));
    c *= 1 - 0.35 * soft * bar(b - float2(0.12, 0), float2(-0.35, 0.35), float2(1.2, 3), 0.5, pixel * 6);
    c = mix(c, float3(0.9, 0.92, 0.95) * (0.82 + 0.18 * step(0.0, sin(b.x * 40))), seats * soft);
    c *= 0.66 + 0.34 * smoothstep(0.0, 1.6, -edge);
    c = mix(float3(dot(c, float3(0.3, 0.6, 0.1))), c, 0.9) * (look.light.x * 0.84 + look.light.y * 0.4);
    return float4(c, 1);
}

/// Around the whole stadium: its last wall, and its shadow on the page.
fragment float4 rimColor(Ground in [[stage_in]], constant Look &look [[buffer(0)]]) {
    float from = outside(in.q, look.rim.xyz), wall = smoothstep(fwidth(in.q.x), 0.0, from);
    float shadow = 0.5 * exp(-max(from, 0.0) / 2.2) + 0.28 * exp(-max(outside(in.q + float2(0, 3), look.rim.xyz), 0.0) / 7);
    return float4(float3(0.4, 0.43, 0.5) * wall, max(wall, shadow));
}

// MARK: - The stands

struct Corner { packed_float3 at; packed_float3 matter; }; // what it is, and where on it
struct Wall { float4 at [[position]]; float3 p, matter; };

vertex Wall wallPlace(uint i [[vertex_id]], constant Look &look [[buffer(0)]], device const Corner *corners [[buffer(1)]]) {
    return { see(corners[i].at, look), corners[i].at, corners[i].matter };
}

fragment float4 wallColor(Wall in [[stage_in]], constant Look &look [[buffer(0)]]) {
    int kind = int(in.matter.x + 0.5);
    float3 g = glow(in.p, look), c, wall = look.wall.rgb, concrete = mix(float3(0.5, 0.54, 0.62), wall, 0.12);
    float along = in.matter.y, up = in.matter.z;
    switch (kind) {
    case 0: c = mix(look.around.rgb * 0.5, concrete, 0.25) * 0.34 * g; break; // under the seats
    case 1: c = mix(wall * 1.25, float3(1), smoothstep(0.86, 0.9, up)) * min(g, 0.9) * 0.8; break; // around the court
    case 2: // the front of a tier
        c = mix(concrete, wall, 0.25) * 0.62 * g;
        c = mix(c, float3(0.03, 0.04, 0.06), smoothstep(0.55, 0.05, up) * 0.85);
        c = mix(c, float3(0.9, 0.94, 1) * g, smoothstep(0.8, 0.84, up) * 0.55);
        c *= 1 - 0.25 * smoothstep(0.05 + fwidth(along), 0.05, abs(fract(along / 3.2) - 0.5) * 3.2);
        break;
    case 3: c = float3(0.93, 0.95, 0.98) * (0.1 + 0.74 * g); break; // its rail
    case 4: c = concrete * (0.58 + 0.22 * step(0.5, fract(up / 0.52))) * g; break; // the stairs
    default: c = mix(concrete, wall, 0.4) * 0.5 * g; // before the first row
    }
    return float4(c, 1);
}

// MARK: - The crowd

struct Person { float4 at; uchar4 shirt, hair, lap, skin; }; // x, y, z, where they look; each colour and a number of their own
struct Seen {
    float4 at [[position]];
    float2 uv;
    float3 shirt [[flat]], hair [[flat]], lap [[flat]], skin [[flat]];
    float bright [[flat]];
};

vertex Seen personPlace(uint i [[vertex_id]], uint n [[instance_id]], constant Look &look [[buffer(0)]], device const Person *people [[buffer(1)]]) {
    Person person = people[n];
    float4 shirt = float4(person.shirt) / 255, hair = float4(person.hair) / 255, lap = float4(person.lap) / 255, skin = float4(person.skin) / 255;
    float who = shirt.a, body = hair.a, far = distance(person.at.xy, look.cheer.yz);
    // It spreads, each one a little late, and each one stays up as long as they like.
    float t = look.cheer.x - far / 110 - 0.3 * lap.a, stay = 1.5 + 1.1 * skin.a;
    float up = step(luck(float2(who + look.crowd.w, body)), look.crowd.x * (1 - smoothstep(0.45, 1.0, far / look.cheer.w))) * smoothstep(0.0, 0.14, t) * (1 - smoothstep(stay, stay + 0.5, t));
    float jump = up * abs(sin(t * (7.5 + 3 * who)));
    float size = 1.206 * (0.95 + 0.22 * body) * (1 + 0.1 * up + 0.1 * jump);
    float turn = person.at.w - M_PI_2_F + 0.25 * up * sin(t * 6 + who * 20);
    float2 a = corner(i), r = size * float2(a.x * cos(turn) - a.y * sin(turn), a.x * sin(turn) + a.y * cos(turn));
    float3 g = glow(person.at.xyz, look);
    Seen out;
    out.at = see(person.at.xyz + float3(r, 0.85 * jump + 0.25 * up), look);
    out.uv = float2((a.x + 0.5 + floor(luck(float2(body, who)) * 3.99) + (up > 0.45 ? 4 : 0)) / 8, 0.5 - a.y);
    out.shirt = mix(float3(dot(shirt.rgb, float3(0.3, 0.6, 0.1))), shirt.rgb, 1.1) * g;
    out.hair = hair.rgb * g;
    out.lap = lap.rgb * g;
    out.skin = skin.rgb * g;
    out.bright = 1 + 0.16 * up;
    return out;
}

fragment float4 personColor(Seen in [[stage_in]], texture2d<float> parts [[texture(0)]], texture2d<float> cover [[texture(1)]]) {
    constexpr sampler s(filter::linear, mip_filter::linear);
    float4 part = parts.sample(s, in.uv, bias(-0.35)) * 1.7;
    float3 c = (in.shirt * part.r + in.lap * part.g + in.hair * part.b + in.skin * part.a) * in.bright;
    float most = max3(c.r, c.g, c.b);
    if (most > 0.8) c *= (0.8 + 0.25 * (1 - exp((0.8 - most) / 0.5))) / most; // the clothes keep their colour in full light
    return float4(c, cover.sample(s, in.uv, bias(-0.35)).r);
}

/// Someone from straight above, in eight ways, four sitting and four standing: drawn once, when the stadium is made. How much of each
/// pixel is shirt, lap, hair and skin, and how much of it is anyone.
struct Sketch { float4 parts [[color(0)]]; float cover [[color(1)]]; };

vertex float4 sketchPlace(uint i [[vertex_id]]) { return float4(corner(i) * 2, 0, 1); }

fragment Sketch sketchColor(float4 at [[position]]) {
    float n = floor(at.x / 128), fat = 0.94 + 0.05 * fmod(n, 4);
    float2 p = float2(fract(at.x / 128) - 0.5, 0.5 - at.y / 128) * 1.04;
    bool up = n > 3, arms = n == 4 || n == 5 || n == 7;
    Sketch out = { float4(0), 0 };
    auto over = [&](float4 part, float cover) { out.parts = mix(out.parts, part, cover); out.cover += (1 - out.cover) * cover; };
    auto oval = [&](float2 middle, float2 size, bool square) {
        float2 q = (p - middle) / size;
        return saturate(0.5 - (length(square ? q * q : q) - 1) * min(size.x, size.y) * 98.5);
    };
    float light = 1 + 0.9 * p.y; // it comes from the court
    over(float4(0), 0.6 * max(0.0, 1 - pow(p.x / 0.36, 2) - pow((p.y + 0.05) / 0.33, 2)));
    if (!up) over(float4(0, light * 0.66, 0, 0), oval(float2(0, 0.17), float2(0.17), true));
    over(float4(light * 1.04, 0, 0, 0), oval(0, float2(0.235 * fat, 0.165), true));
    over(float4(0.55, 0, 0, 0), 0.5 * oval(float2(0, -0.13), float2(0.2, 0.03), true));
    for (int side = -1; side <= 1; side += 2) {
        float hand = (luck(float2(n, side)) - 0.5) * 0.1;
        if (up && arms) {
            over(float4(light * 0.86, 0, 0, 0), oval(float2(0.2 * side + hand, 0.17), float2(0.055, 0.15), false));
            over(float4(0, 0, 0, 1.14), oval(float2(0.215 * side + hand * 1.6, 0.32), float2(0.05, 0.06), false));
        } else if (!up) {
            over(float4(0, 0, 0, 0.8), 0.7 * oval(float2(0.13 * side, 0.2), float2(0.038, 0.04), false));
        }
    }
    over(float4(0, 0, 0, 0.95), oval(float2(0, 0.108), float2(0.084, 0.085), false));
    over(float4(0, 0, 1.36 - 2.6 * length(p - float2(0, 0.115)), 0), oval(float2(0, 0.065 + 0.01 * fmod(n, 2)), float2(0.105, 0.112), false));
    out.parts /= 1.7;
    return out;
}

// MARK: - The flashes

struct Flash { float4 at [[position]]; float2 q; float light; };

/// Each camera goes off again and again while the crowd is up.
vertex Flash flashPlace(uint i [[vertex_id]], uint n [[instance_id]], constant Look &look [[buffer(0)]], device const Person *people [[buffer(1)]], constant uint &many [[buffer(2)]]) {
    float2 dice = float2(n, 17 * look.crowd.w);
    float3 at = people[min(uint(luck(dice) * many), many - 1)].at.xyz + float3(0, 0, 1);
    float far = distance(at.xy, look.cheer.yz), size = luck(dice + 0.3);
    float t = look.cheer.x - far / 242 - 0.63 * pow(luck(dice + 0.5), 1.6);
    t = t > 0 && t < 1.6 && far < look.cheer.w ? fmod(t, 0.42 + 0.6 * luck(dice + 0.7)) : 9;
    Flash out;
    out.light = smoothstep(0.0, 0.02, t) * exp(-6 * t) * step(luck(dice + 0.9), look.crowd.y);
    out.q = corner(i) * 2;
    out.at = see(at, look);
    out.at.xy += out.q / 2 * look.crowd.z * (0.62 + 1.9 * size * size * size) / look.shift.w * float2(1 / look.turn.w, 1) * out.at.w;
    if (out.light < 0.01) out.at = float4(2, 2, 2, 1);
    return out;
}

fragment float4 flashColor(Flash in [[stage_in]]) {
    float d = length(in.q);
    float2 p = abs(in.q);
    float rays = exp(-p.y * 60 - p.x * 5) + 0.6 * exp(-p.x * 60 - p.y * 6);
    return float4(float3(0.94, 0.97, 1) * (3.2 * exp(-d * d * 110) + 0.95 * exp(-d * 5.5) + 1.3 * rays) * (1 - smoothstep(0.6, 1.0, d)) * in.light, 0);
}

// MARK: - The film

struct Film { float4 how; float4 more; }; // speed, glow, dark edges, light; turn, how much of it is left, width for height, time
struct Screen { float4 at [[position]]; float2 uv; };

vertex Screen filmPlace(uint i [[vertex_id]]) { float2 a = corner(i); return { float4(a * 2, 0, 1), float2(a.x + 0.5, 0.5 - a.y) }; }

/// From the stadium to the screen: the blur of the speed, the glow of what is bright, darker edges.
fragment float4 filmColor(Screen in [[stage_in]], constant Film &film [[buffer(0)]], texture2d<float> scene [[texture(0)]]) {
    constexpr sampler s(filter::linear, mip_filter::linear, address::mirrored_repeat);
    float2 from = in.uv - 0.5;
    float noise = luck(in.at.xy + fract(film.more.w)) - 0.5, wide = film.more.z;
    float3 c = 0;
    if (film.how.x + abs(film.more.x) > 0.002) {
        for (int i = 0; i < 12; i++) {
            float t = (i + 0.5 + noise) / 12 - 0.5, turn = film.more.x * t;
            float2 e = from * (1 - film.how.x * t) * float2(wide, 1);
            e = float2(e.x * cos(turn) - e.y * sin(turn), e.x * sin(turn) + e.y * cos(turn)) / float2(wide, 1);
            c += scene.sample(s, 0.5 + e, level(0)).rgb / 12;
        }
    } else {
        c = scene.sample(s, in.uv, level(0)).rgb;
    }
    float3 around = scene.sample(s, in.uv, level(3)).rgb * 0.3 + scene.sample(s, in.uv, level(4.5)).rgb * 0.4 + scene.sample(s, in.uv, level(6)).rgb * 0.3;
    c += max(around - 0.42, 0.0) * 1.7 * film.how.y;
    float2 v = from * float2(0.95, 0.8);
    c *= (1 - film.how.z * smoothstep(0.12, 0.62, dot(v, v) * 1.9)) * film.how.w;
    c = min(c / (1 + max(c - 0.82, 0.0) * 0.55), 1.0);
    return float4(c + noise / 255, 1) * film.more.y;
}
