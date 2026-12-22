#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uOpacity;
uniform float uIsDark;
uniform sampler2D uTexture;

out vec4 fragColor;

float sdCapsule(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - (halfSize - vec2(r));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 sampleTex(vec2 uv) {
    vec2 s = clamp(uv, vec2(0.002), vec2(0.998));
#ifdef IMPELLER_TARGET_OPENGLES
    s.y = 1.0 - s.y;
#endif
    return texture(uTexture, s).rgb;
}

vec3 sampleBlurred(vec2 basePx, vec2 invSize, float blurPx) {
    if (blurPx <= 0.25) {
        return sampleTex(basePx * invSize);
    }
    vec3 sum = sampleTex(basePx * invSize) * 0.28;
    sum += sampleTex((basePx + vec2( blurPx,  0.0)) * invSize) * 0.18;
    sum += sampleTex((basePx + vec2(-blurPx,  0.0)) * invSize) * 0.18;
    sum += sampleTex((basePx + vec2( 0.0,  blurPx)) * invSize) * 0.18;
    sum += sampleTex((basePx + vec2( 0.0, -blurPx)) * invSize) * 0.18;
    return sum;
}

void main() {
    vec2 safeSize = max(uSize, vec2(2.0));
    vec2 invSize = 1.0 / safeSize;
    vec2 localPx = FlutterFragCoord().xy;

    vec2 halfSize = safeSize * 0.5;
    float radius = min(halfSize.x, halfSize.y);
    vec2 p = localPx - halfSize;

    float sd = sdCapsule(p, halfSize, radius);
    float distIn = max(0.0, -sd);

    // Surface normal at the rounded capsule bevel
    vec2 grad = vec2(
        sdCapsule(p + vec2(1.0, 0.0), halfSize, radius) - sdCapsule(p - vec2(1.0, 0.0), halfSize, radius),
        sdCapsule(p + vec2(0.0, 1.0), halfSize, radius) - sdCapsule(p - vec2(0.0, 1.0), halfSize, radius)
    );
    vec2 n = normalize(grad + vec2(1e-5));

    // Curved-edge SDF lens refraction + subtle 1.03x convex magnification
    float bevel = min(22.0, radius * 0.72);
    float edgeT = clamp(1.0 - distIn / bevel, 0.0, 1.0);
    float disp = pow(edgeT, 1.85) * 18.0;

    // Subtle organic liquid ripple
    vec2 wave = vec2(
        sin(localPx.y * 0.14 + localPx.x * 0.04),
        cos(localPx.x * 0.09 + localPx.y * 0.12)
    ) * 1.1;

    vec2 basePx = localPx - p * 0.03 + wave;
    float blurPx = uOpacity * 9.0;

    // Chromatic dispersion at curved glass rim
    float rCh = sampleBlurred(basePx - n * disp * 1.16, invSize, blurPx).r;
    float gCh = sampleBlurred(basePx - n * disp * 1.00, invSize, blurPx).g;
    float bCh = sampleBlurred(basePx - n * disp * 0.84, invSize, blurPx).b;
    vec3 col = vec3(rCh, gCh, bCh);

    // Vibrancy / saturate(1.42)
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    col = clamp(mix(vec3(lum), col, 1.42), 0.0, 1.0);

    // Diagonal glass sheen + frosted tint scaled by uOpacity (1%..45%)
    float diag = (localPx.x * invSize.x * 0.5 + localPx.y * invSize.y * 0.5);
    float sheen = (1.0 - diag) * (0.04 + uOpacity * 0.34);
    col = mix(col, vec3(1.0), sheen);

    vec3 tintCol = uIsDark > 0.5 ? vec3(0.063, 0.102, 0.180) : vec3(1.0);
    float tintAmt = uOpacity * (uIsDark > 0.5 ? 0.65 : 0.78);
    col = mix(col, tintCol, tintAmt);

    // Specular Fresnel rim highlight
    float rim = clamp(1.0 - distIn / 3.4, 0.0, 1.0);
    float lightDir = clamp(dot(n, normalize(vec2(-0.45, -0.89))) * 0.5 + 0.5, 0.0, 1.0);
    float spec = pow(rim, 1.35) * (0.28 + 0.58 * lightDir);
    col = clamp(col + vec3(spec), 0.0, 1.0);

    fragColor = vec4(col, 1.0);
}
