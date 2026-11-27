#version 440
// DATARAIN — two depth layers of falling holographic glyph streams with a cyan/magenta palette.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 res;
};

const vec3 CYAN    = vec3(0.0, 0.898, 1.0);
const vec3 MAGENTA = vec3(1.0, 0.165, 0.427);

float hash(float n) { return fract(sin(n) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// procedural 5x7 glyph: left-right mirrored random bits read like alien script
float glyph(vec2 f, float seed) {
    vec2 g = floor(f * vec2(5.0, 7.0));
    if (f.x < 0.0 || f.x >= 1.0 || f.y < 0.0 || f.y >= 1.0) return 0.0;
    float mx = min(g.x, 4.0 - g.x);
    return step(0.5, hash2(vec2(mx, g.y) + seed * 17.0));
}

vec3 rain(vec2 px, float cw, float ch, float speedMul, float bright) {
    float col = floor(px.x / cw);
    float cs = hash(col * 1.31);
    float speed = (0.25 + cs * 0.75) * speedMul;
    float rows = res.y / ch;
    float row = floor(px.y / ch);
    // stream head position in rows (wraps with a random gap)
    float len = 8.0 + floor(hash(col * 7.7) * 22.0);
    float cyc = rows + len + 20.0 * hash(col * 3.3);
    float head = mod(time * speed * 12.0 + cs * 500.0, cyc);
    float dist = head - row;                                   // 0 at head, grows up the trail
    if (dist < 0.0 || dist > len) return vec3(0.0);

    // glyph changes now and then
    float seed = hash2(vec2(col, row)) * 100.0 + floor(time * (1.5 + 4.0 * hash2(vec2(row, col))));
    vec2 f = vec2(fract(px.x / cw), fract(px.y / ch));
    f = (f - vec2(0.15, 0.1)) / vec2(0.7, 0.8);
    float g = glyph(f, seed);

    float t = 1.0 - dist / len;
    vec3 c = mix(CYAN * 0.55, CYAN, t);
    if (hash(col * 5.1) > 0.82) c = mix(MAGENTA * 0.6, MAGENTA, t);   // some magenta streams
    if (dist < 1.0) c = vec3(0.85, 1.0, 1.0);                          // white-hot head
    return c * g * pow(t, 1.6) * bright;
}

void main() {
    vec2 px = qt_TexCoord0 * res;
    vec3 col = vec3(0.004, 0.012, 0.024);

    // faint hex-ish dot grid behind everything
    vec2 gd = fract(px / 24.0) - 0.5;
    col += CYAN * 0.035 * smoothstep(0.08, 0.0, length(gd));

    col += rain(px, 10.0, 14.0, 0.6, 0.45);        // far layer: small, slow, dim
    col += rain(px + vec2(5.0, 0.0), 18.0, 24.0, 1.0, 1.0);  // near layer

    // slow holographic interference bands
    float band = sin(qt_TexCoord0.y * 9.0 - time * 0.6) * 0.5 + 0.5;
    col *= 0.85 + 0.25 * band;
    // occasional glitch flash row
    float gt = floor(time * 10.0);
    if (hash(gt) > 0.98 && abs(qt_TexCoord0.y - hash(gt + 4.0)) < 0.004) col += CYAN * 0.4;

    col *= 0.9 + 0.1 * sin(px.y * 3.14159);         // scanlines
    vec2 v = qt_TexCoord0 - 0.5;
    col *= 1.0 - dot(v, v) * 1.1;                    // vignette
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
