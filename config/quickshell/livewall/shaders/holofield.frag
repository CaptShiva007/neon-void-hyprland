#version 440
// HOLOFIELD — drifting holographic plasma clouds over a perspective dot lattice (backdrop for the HUD scene).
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

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x),
               mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) { v += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; }
    return v;
}

void main() {
    float aspect = res.x / res.y;
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    vec3 col = vec3(0.004, 0.01, 0.025);

    // domain-warped plasma
    vec2 q = vec2(fbm(p * 1.6 + time * 0.03), fbm(p * 1.6 - time * 0.025 + 5.2));
    float n = fbm(p * 2.2 + q * 1.8 + time * 0.02);
    vec3 cloud = mix(PURPLE * 0.6, CYAN, smoothstep(0.35, 0.8, n));
    cloud = mix(cloud, MAGENTA, smoothstep(0.62, 0.9, q.x) * 0.6);
    col += cloud * pow(n, 2.6) * 0.55;

    // dot lattice, gently breathing
    vec2 g = fract(uv * res / 28.0) - 0.5;
    float dotv = smoothstep(0.07, 0.0, length(g));
    col += CYAN * dotv * (0.05 + 0.08 * n);

    // slow sweeping scan band
    float scan = exp(-pow((uv.y - fract(time * 0.05)) * 18.0, 2.0));
    col += CYAN * scan * 0.07;

    col *= 0.9 + 0.1 * sin(uv.y * res.y * 3.14159);
    vec2 v = uv - 0.5;
    col *= 1.0 - dot(v, v) * 1.0;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
