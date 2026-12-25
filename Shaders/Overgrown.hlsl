#ifndef OVERGROWN_INCLUDED
#define OVERGROWN_INCLUDED
// Shared look for the whole city: toon light with tinted shadows, drifting cloud shadows and painted aerial haze.
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

// Set by CityMood.cs
float _Overgrowth;      // 0 = city still lived in, 1 = fully reclaimed
float _CityTime;        // seconds; runs faster during the time-lapse
float3 _ShadowTint, _SkyFill, _SkyTop, _SkyMid, _SkyHorizon, _HazeColor, _HazeSun;
float4 _HazeParams;     // x density, y height falloff, z start distance, w max amount
float4 _FoliageWarm;    // rgb tint of sunlit leaves, w amount
TEXTURE2D(_CityNoise); SAMPLER(sampler_CityNoise);

float4 CityNoise(float2 uv) { return SAMPLE_TEXTURE2D(_CityNoise, sampler_CityNoise, uv); }
float4 CityNoiseLod(float2 uv) { return SAMPLE_TEXTURE2D_LOD(_CityNoise, sampler_CityNoise, uv, 0); }
float Hash21(float2 p) { p = frac(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return frac(p.x * p.y); }

// How far something with growth threshold t has grown (with a small overshoot)
float Grow(float t)
{
    float k = saturate((_Overgrowth * 1.12 - t) / 0.12);
    return k * (1.0 + 0.35 * (1.0 - k) * k * 2.0);
}

float4 TriNoise(float3 p, float3 n, float scale)
{
    float3 w = pow(abs(n), 4); w /= (w.x + w.y + w.z);
    p *= scale;
    float3 dx = ddx(p), dy = ddy(p);
    [branch] if (max(w.x, max(w.y, w.z)) > 0.999) // flat walls, floors and roofs only need the side they face
    {
        float2 uv = w.x > 0.5 ? p.zy : w.y > 0.5 ? p.xz : p.xy, ux = w.x > 0.5 ? dx.zy : w.y > 0.5 ? dx.xz : dx.xy, uy = w.x > 0.5 ? dy.zy : w.y > 0.5 ? dy.xz : dy.xy;
        return SAMPLE_TEXTURE2D_GRAD(_CityNoise, sampler_CityNoise, uv, ux, uy);
    }
    return SAMPLE_TEXTURE2D_GRAD(_CityNoise, sampler_CityNoise, p.zy, dx.zy, dy.zy) * w.x + SAMPLE_TEXTURE2D_GRAD(_CityNoise, sampler_CityNoise, p.xz, dx.xz, dy.xz) * w.y + SAMPLE_TEXTURE2D_GRAD(_CityNoise, sampler_CityNoise, p.xy, dx.xy, dy.xy) * w.z;
}

float3 Wind(float3 p, float amount)
{
    float gust = CityNoiseLod(p.xz * 0.012 - _CityTime * float2(0.045, 0.02)).r;
    float sway = sin(_CityTime * 1.7 + p.x * 0.35 + p.z * 0.27) * 0.35 + sin(_CityTime * 3.9 + p.x * 1.3 + p.y) * 0.12;
    return float3(1, -0.12, 0.45) * (gust * 1.3 - 0.25 + sway) * amount;
}

float CloudShadow(float3 p, float3 l)
{
    float2 q = p.xz - l.xz / max(l.y, 0.2) * p.y;
    float n = CityNoiseLod(q * 0.0042 + _CityTime * float2(0.0035, 0.0016)).r;
    return lerp(0.25, 1.0, smoothstep(0.24, 0.40, n));
}

float3 SkyGradient(float3 d)
{
    float y = max(d.y, 0);
    float3 c = lerp(_SkyHorizon, _SkyMid, smoothstep(0.0, 0.22, y));
    c = lerp(c, _SkyTop, smoothstep(0.12, 0.75, y));
    float s = saturate(dot(d, _MainLightPosition.xyz));
    return c + _HazeSun * (pow(s, 6) * 0.22 + pow(s, 60) * 0.35);
}

float3 Haze(float3 col, float3 p)
{
    float3 v = p - _WorldSpaceCameraPos; float d = length(v); v /= max(d, 1e-3);
    float h = exp(-max(p.y, 0) * _HazeParams.y);
    float f = (1 - exp(-max(d - _HazeParams.z, 0) * _HazeParams.x * (0.35 + 0.65 * h))) * _HazeParams.w;
    float s = pow(saturate(dot(v, _MainLightPosition.xyz)), 5);
    return lerp(col, _HazeColor + _HazeSun * s * 0.45, f);
}

struct ToonIn { float3 albedo, normal, pos; float ao, wrap; };

float CityShadow(float3 pos)
{
#if defined(_MAIN_LIGHT_SHADOWS) || defined(_MAIN_LIGHT_SHADOWS_CASCADE)
    float4 sc = TransformWorldToShadowCoord(pos);
    float s = MainLightRealtimeShadow(sc);
    return lerp(s, 1, GetMainLightShadowFade(pos));
#else
    return 1;
#endif
}

float3 Toon(ToonIn i, float shadow)
{
    float3 l = _MainLightPosition.xyz;
    float nl = dot(i.normal, l) * (1 - i.wrap) + i.wrap;
    float band = smoothstep(0.02, 0.16, nl) * 0.78 + smoothstep(0.42, 0.62, nl) * 0.22;
    float lit = band * shadow * CloudShadow(i.pos, l);
    float3 amb = lerp(_ShadowTint, _SkyFill, saturate(i.normal.y * 0.5 + 0.5)) * lerp(0.55, 1, i.ao);
    float3 warm = float3(1.0, 0.86, 0.70) * 0.10 * saturate(-i.normal.y + 0.3) * _MainLightColor.rgb; // light bounced off the ground
    return i.albedo * (amb + warm + _MainLightColor.rgb * lit * lerp(0.8, 1, i.ao));
}

float ScreenAO(float4 positionCS)
{
#if defined(_SCREEN_SPACE_OCCLUSION)
    return SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(positionCS));
#else
    return 1;
#endif
}

float4 ShadowClip(float3 posWS, float3 nWS, float bias)
{
    float4 cs = TransformWorldToHClip(ApplyShadowBias(posWS, nWS, _MainLightPosition.xyz) - _MainLightPosition.xyz * bias);
#if UNITY_REVERSED_Z
    cs.z = min(cs.z, UNITY_NEAR_CLIP_VALUE);
#else
    cs.z = max(cs.z, UNITY_NEAR_CLIP_VALUE);
#endif
    return cs;
}
#endif
