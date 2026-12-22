#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec4 uRect;
uniform float uOpacity;
uniform float uIsDark;
uniform float uDpr;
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
    if (blurPx <= 0.35) {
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

    float dpr = max(uDpr, 1.0);
    vec2 dockCenter = uRect.xy + uRect.zw * 0.5;
    vec2 halfSize = max(uRect.zw * 0.5, vec2(10.0));
    float radius = min(halfSize.x, halfSize.y);
    vec2 p = localPx - dockCenter;

    float sd = sdCapsule(p, halfSize, radius);
    float distIn = max(0.0, -sd);

    // Surface normal at the rounded capsule bevel
    vec2 grad = vec2(
        sdCapsule(p + vec2(1.0, 0.0), halfSize, radius) - sdCapsule(p - vec2(1.0, 0.0), halfSize, radius),
        sdCapsule(p + vec2(0.0, 1.0), halfSize, radius) - sdCapsule(p - vec2(0.0, 1.0), halfSize, radius)
    );
    vec2 n = normalize(grad + vec2(1e-5));

    // 1:1 alignment in the center; ONLY the curved outer bevel refracts!
    float bevel = min(16.0 * dpr, radius * 0.62);
    float edgeT = clamp(1.0 - distIn / bevel, 0.0, 1.0);
    float disp = pow(edgeT, 2.2) * (14.0 * dpr);

    float blurPx = uOpacity * (8.0 * dpr);

    // Clean optical refraction at curved glass rim (subtle 2% dispersion, no rainbow fringes)
    float rCh = sampleBlurred(localPx - n * disp * 1.02, invSize, blurPx).r;
    float gCh = sampleBlurred(localPx - n * disp * 1.00, invSize, blurPx).g;
    float bCh = sampleBlurred(localPx - n * disp * 0.98, invSize, blurPx).b;
    vec3 col = vec3(rCh, gCh, bCh);

    // Vibrancy / saturate(1.38)
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    col = clamp(mix(vec3(lum), col, 1.38), 0.0, 1.0);

    // Frosted tint scaled by uOpacity (1%..45%)
    vec3 tintCol = uIsDark > 0.5 ? vec3(0.063, 0.102, 0.180) : vec3(1.0);
    float tintAmt = uOpacity * (uIsDark > 0.5 ? 0.65 : 0.78);
    col = mix(col, tintCol, tintAmt);

    // Crisp Specular Fresnel rim highlight
    float rim = clamp(1.0 - distIn / (2.6 * dpr), 0.0, 1.0);
    float lightDir = clamp(dot(n, normalize(vec2(-0.45, -0.89))) * 0.5 + 0.5, 0.0, 1.0);
    float spec = pow(rim, 1.4) * (0.26 + 0.56 * lightDir);
    col = clamp(col + vec3(spec), 0.0, 1.0);

    fragColor = vec4(col, 1.0);
}
