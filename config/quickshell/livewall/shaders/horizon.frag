#version 440
// HORIZON — neon perspective grid racing toward a holographic sun behind a procedural skyline.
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
const vec3 PURPLE  = vec3(0.741, 0.0, 1.0);
const float HZ     = 0.40;                 // horizon height (0 = bottom)

float hash(float n) { return fract(sin(n) * 43758.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// anti-aliased grid line
float gridLine(float v, float width) {
    float d = abs(fract(v - 0.5) - 0.5);
    float w = fwidth(v) * width;
    return 1.0 - smoothstep(0.0, w, d);
}

void main() {
    float aspect = res.x / res.y;
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);   // y up
    // rare glitch: a horizontal slice jumps sideways for a few frames
    float gt = floor(time * 8.0);
    if (hash(gt) > 0.985) {
        float band = hash(gt + 1.0);
        if (abs(uv.y - band) < 0.03) uv.x += (hash(gt + 2.0) - 0.5) * 0.06;
    }
    vec2 p = vec2((uv.x - 0.5) * aspect, uv.y);
    vec3 col = vec3(0.0);

    if (uv.y > HZ) {
        // ---------------------------------------------------------------- sky
        float h = (uv.y - HZ) / (1.0 - HZ);
        col = mix(vec3(0.16, 0.02, 0.22), vec3(0.008, 0.016, 0.05), pow(h, 0.45));
        col += MAGENTA * 0.35 * exp(-h * 9.0);                       // horizon glow

        // stars (twinkling)
        vec2 sc = floor(p * 140.0);
        float s = hash2(sc);
        if (s > 0.992) {
            float tw = 0.5 + 0.5 * sin(time * (1.0 + s * 3.0) + s * 40.0);
            vec2 f = fract(p * 140.0) - 0.5;
            col += mix(CYAN, vec3(1.0), 0.5) * tw * smoothstep(0.25, 0.0, length(f)) * h;
        }

        // holographic sun
        vec2 sc0 = vec2(0.0, HZ + 0.2);
        float r = length(p - sc0);
        float R = 0.22;
        if (r < R) {
            float k = (p.y - (sc0.y - R)) / (2.0 * R);              // 0 bottom → 1 top
            vec3 sun = mix(MAGENTA, mix(PURPLE, CYAN, 0.6), smoothstep(0.1, 1.0, k));
            // scrolling slats cut into the lower half, thicker toward the bottom
            float slat = fract(k * 11.0 + time * 0.25);
            float cut = step(slat, (0.55 - k) * 1.1) * step(k, 0.55);
            // inner hologram scanlines
            sun *= 0.85 + 0.15 * sin(p.y * res.y * 1.2);
            col = mix(col, sun * 1.25, (1.0 - cut) * smoothstep(R, R - 0.004, r));
        }
        col += MAGENTA * 0.25 * exp(-max(r - R, 0.0) * 12.0) * step(R, r);   // sun halo

        // skyline: two parallax layers of procedural buildings
        for (int layer = 0; layer < 2; layer++) {
            float fl = float(layer);
            float scale = mix(34.0, 20.0, fl);
            float x = p.x * scale + fl * 17.3 + time * mix(0.04, 0.09, fl);
            float id = floor(x);
            float bh = HZ + (0.03 + 0.17 * pow(hash(id + fl * 91.0), 2.2)) * mix(0.75, 1.0, fl);
            // occasional spire
            if (hash(id * 3.1 + fl) > 0.86) bh += 0.05 * smoothstep(0.5, 0.0, abs(fract(x) - 0.5));
            if (uv.y < bh) {
                vec3 b = mix(vec3(0.03, 0.02, 0.07), vec3(0.008, 0.01, 0.025), fl);
                // lit windows, some flickering
                vec2 w = vec2(fract(x) * 6.0, (uv.y - HZ) * 170.0);
                vec2 wid = floor(w) + id * 13.0;
                float lit = step(0.72, hash2(wid + fl)) * step(0.2, fract(w.x)) * step(0.35, fract(w.y));
                lit *= 0.6 + 0.4 * step(0.5, hash2(wid + floor(time * 0.7 + hash2(wid) * 9.0)));
                b += mix(CYAN, MAGENTA, step(0.6, hash2(wid * 1.7))) * lit * mix(0.35, 0.6, fl);
                // neon rim on rooftops
                b += mix(MAGENTA, CYAN, fl) * smoothstep(0.004, 0.0, bh - uv.y) * 0.9;
                col = b;
            }
        }
    } else {
        // ---------------------------------------------------------------- floor grid
        float d = HZ - uv.y;                                         // 0 at horizon
        float z = 0.35 / max(d, 1e-4);                               // depth
        float gx = p.x * z * 2.2;
        float gz = z * 1.6 + time * 1.4;
        float lines = max(gridLine(gx, 1.4), gridLine(gz, 1.4));
        float fade = smoothstep(0.0, 0.18, d);                       // dissolve into the horizon haze
        col = vec3(0.012, 0.004, 0.03);
        col += mix(MAGENTA, PURPLE, 0.3) * lines * (0.35 + 0.9 * fade);
        col += CYAN * gridLine(gx, 1.4) * 0.35 * fade;
        // sun reflection streak
        col += MAGENTA * 0.35 * exp(-abs(p.x) * 9.0) * (1.0 - fade * 0.7);
        col += MAGENTA * 0.45 * exp(-d * 25.0);                      // haze line at the horizon
    }

    // CRT/hologram finish: scanlines, grain, vignette
    col *= 0.9 + 0.1 * sin(qt_TexCoord0.y * res.y * 3.14159);
    col += (hash2(qt_TexCoord0 * res + fract(time) * 100.0) - 0.5) * 0.025;
    vec2 v = qt_TexCoord0 - 0.5;
    col *= 1.0 - dot(v, v) * 0.9;

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
