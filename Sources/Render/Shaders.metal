#include <metal_stdlib>
using namespace metal;

// Keep in sync with ShaderUniforms in BeautyParams.swift.
struct Uniforms {
    float smoothing;
    float whitening;
    float lutIntensity;
    float eyeEnlarge;
    float faceSlim;
    uint  hasFace;
    float2 leftEye;
    float2 rightEye;
    float eyeRadius;
    float2 texelSize;
};

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

vertex VertexOut fullscreenVertex(uint vid [[vertex_id]]) {
    float2 pos = float2((vid << 1) & 2, vid & 2);
    VertexOut out;
    out.position = float4(pos * 2.0 - 1.0, 0.0, 1.0);
    out.uv = float2(pos.x, 1.0 - pos.y);
    return out;
}

static float3 yuvToRgb(texture2d<float> luma, texture2d<float> chroma, sampler s, float2 uv) {
    float y = luma.sample(s, uv).r;
    float2 cbcr = chroma.sample(s, uv).rg - 0.5;
    // BT.709 full range
    return float3(y + 1.5748 * cbcr.y,
                  y - 0.1873 * cbcr.x - 0.4681 * cbcr.y,
                  y + 1.8556 * cbcr.x);
}

// Big eyes: radial magnification around each eye center.
static float2 enlargeEye(float2 uv, float2 center, float radius, float strength) {
    float2 d = uv - center;
    float dist = length(d);
    if (dist >= radius || radius <= 0.0) return uv;
    float k = 1.0 - strength * 0.4 * (1.0 - smoothstep(0.0, radius, dist));
    return center + d * k;
}

fragment float4 beautyFragment(VertexOut in [[stage_in]],
                               texture2d<float> luma [[texture(0)]],
                               texture2d<float> chroma [[texture(1)]],
                               constant Uniforms &u [[buffer(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 uv = in.uv;

    // 1. Warp (inverse mapping). TODO: face slim along the jawline, background mask.
    if (u.hasFace != 0 && u.eyeEnlarge > 0.0) {
        uv = enlargeEye(uv, u.leftEye, u.eyeRadius, u.eyeEnlarge);
        uv = enlargeEye(uv, u.rightEye, u.eyeRadius, u.eyeEnlarge);
    }

    float3 color = yuvToRgb(luma, chroma, s, uv);

    // 2. Smoothing placeholder: edge-aware 3x3 blur on luma difference.
    // TODO: replace with half-resolution guided filter + skin mask (see README).
    if (u.smoothing > 0.0) {
        float3 sum = color;
        float wsum = 1.0;
        for (int dy = -1; dy <= 1; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
                if (dx == 0 && dy == 0) continue;
                float2 o = float2(dx, dy) * u.texelSize * 3.0;
                float3 c = yuvToRgb(luma, chroma, s, uv + o);
                float w = exp(-dot(c - color, c - color) * 40.0);
                sum += c * w;
                wsum += w;
            }
        }
        color = mix(color, sum / wsum, u.smoothing);
    }

    // 3. Whitening: gentle log curve. TODO: 3D LUT sampling for filters.
    if (u.whitening > 0.0) {
        float b = 1.0 + u.whitening * 2.0;
        color = mix(color, log(color * (b - 1.0) + 1.0) / log(b), u.whitening);
    }

    return float4(saturate(color), 1.0);
}
