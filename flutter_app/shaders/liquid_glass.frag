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

// Smooth 12-tap circular disk blur (no cross/ghosting artifacts, no ImageFilter.blur coordinate shift)
vec3 sampleSmoothBlur(vec2 centerPx, vec2 invSize, float radiusPx) {
    if (radiusPx <= 0.4) {
        return sampleTex(centerPx * invSize);
    }
    vec3 acc = sampleTex(centerPx * invSize) * 0.16;
    // Inner ring (4 taps at 0.45 * radius)
    float r1 = radiusPx * 0.45;
    acc += sampleTex((centerPx + vec2( r1,  0.0)) * invSize) * 0.075;
    acc += sampleTex((centerPx + vec2(-r1,  0.0)) * invSize) * 0.075;
    acc += sampleTex((centerPx + vec2( 0.0,  r1)) * invSize) * 0.075;
    acc += sampleTex((centerPx + vec2( 0.0, -r1)) * invSize) * 0.075;
    // Outer ring (8 taps at 1.0 * radius)
    float r2 = radiusPx;
    float d2 = radiusPx * 0.7071;
    acc += sampleTex((centerPx + vec2( r2,  0.0)) * invSize) * 0.0675;
    acc += sampleTex((centerPx + vec2(-r2,  0.0)) * invSize) * 0.0675;
    acc += sampleTex((centerPx + vec2( 0.0,  r2)) * invSize) * 0.0675;
    acc += sampleTex((centerPx + vec2( 0.0, -r2)) * invSize) * 0.0675;
    acc += sampleTex((centerPx + vec2( d2,  d2)) * invSize) * 0.0675;
    acc += sampleTex((centerPx + vec2(-d2,  d2)) * invSize) * 0.0675;
    acc += sampleTex((centerPx + vec2( d2, -d2)) * invSize) * 0.0675;
    acc += sampleTex((centerPx + vec2(-d2, -d2)) * invSize) * 0.0675;
    return acc;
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
    float bevel = min(15.0 * dpr, radius * 0.60);
    float edgeT = clamp(1.0 - distIn / bevel, 0.0, 1.0);
    float disp = pow(edgeT, 2.2) * (13.0 * dpr);

    // Smooth circular blur scaled by uOpacity (0px at 1% -> ~11px at 45%)
    float blurPx = max(0.0, (uOpacity - 0.01)) * (24.0 * dpr);
    vec3 col = sampleSmoothBlur(localPx - n * disp, invSize, blurPx);

    // Vibrancy / saturate(1.30)
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    col = clamp(mix(vec3(lum), col, 1.30), 0.0, 1.0);

    // Frosted tint scaled by uOpacity (1%..45%)
    vec3 tintCol = uIsDark > 0.5 ? vec3(0.063, 0.102, 0.180) : vec3(1.0);
    float tintAmt = uOpacity * (uIsDark > 0.5 ? 0.68 : 0.78);
    col = mix(col, tintCol, tintAmt);

    // Specular Fresnel rim highlight ONLY strictly inside the 2px border (never white-out!)
    float insideMask = step(sd, 0.0);
    float rim = clamp(1.0 - distIn / (2.2 * dpr), 0.0, 1.0) * insideMask;
    float lightDir = clamp(dot(n, normalize(vec2(-0.45, -0.89))) * 0.5 + 0.5, 0.0, 1.0);
    float spec = pow(rim, 1.5) * (0.22 + 0.45 * lightDir);
    col = clamp(col + vec3(spec), 0.0, 1.0);

    fragColor = vec4(col, 1.0);
}
