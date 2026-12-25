#ifndef OVERGROWN_INCLUDED
#define OVERGROWN_INCLUDED
// Shared look for the whole city: toon light with tinted shadows, drifting cloud shadows and painted aerial haze.
// Only the main directional light is used.
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

// Set by CityMood.cs
float _Overgrowth;                      // 0 = city still lived in, 1 = fully reclaimed
float _CityTime;                        // seconds; runs faster during the time-lapse
float3 _ShadowTint, _SkyFill;           // light in the shade, light from the sky
float3 _SkyTop, _SkyMid, _SkyHorizon;
float3 _HazeColor, _HazeSun;            // haze, and the extra glow towards the sun
float4 _HazeParams;                     // x density, y height falloff, z start distance, w max amount
float3 _CloudLit, _CloudShade;
float4 _FoliageWarm;                    // rgb tint of sunlit leaves, w amount

// Tiling noise used for everything: r large blobs, g fine blobs, b distance to the nearest crack, a random value per plate
TEXTURE2D(_CityNoise); SAMPLER(sampler_CityNoise);

float4 CityNoise(float2 uv) { return SAMPLE_TEXTURE2D(_CityNoise, sampler_CityNoise, uv); }
float4 CityNoiseLod(float2 uv) { return SAMPLE_TEXTURE2D_LOD(_CityNoise, sampler_CityNoise, uv, 0); }
float4 CityNoiseGrad(float2 uv, float2 dx, float2 dy) { return SAMPLE_TEXTURE2D_GRAD(_CityNoise, sampler_CityNoise, uv, dx, dy); }

float Hash21(float2 p)
{
    p = frac(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return frac(p.x * p.y);
}

// ---------------------------------------------------------------- Growth and wind

// How big something with this growth threshold is now: 0 = not there yet, 1 = full size, a little more on the way
float Grow(float threshold)
{
    float k = saturate((_Overgrowth * 1.12 - threshold) / 0.12);
    return k * (1.0 + 0.35 * (1.0 - k) * k * 2.0);
}

// How strongly the wind blows here, 0..1. Gusts are blobs of noise that drift over the city.
float Gust(float2 position)
{
    return CityNoiseLod(position * 0.012 - _CityTime * float2(0.045, 0.02)).r;
}

// How far the wind pushes something at this position (m)
float3 Wind(float3 position, float amount)
{
    float slowSway = sin(_CityTime * 1.7 + position.x * 0.35 + position.z * 0.27) * 0.35;
    float quickSway = sin(_CityTime * 3.9 + position.x * 1.3 + position.y) * 0.12;
    float3 direction = float3(1, -0.12, 0.45);
    return direction * (Gust(position.xz) * 1.3 - 0.25 + (slowSway + quickSway)) * amount;
}

// ---------------------------------------------------------------- Patterns

// Noise projected along the three axes, so every surface is covered without UVs
float4 TriNoise(float3 position, float3 normal, float scale)
{
    float3 weight = pow(abs(normal), 4);
    weight /= weight.x + weight.y + weight.z;

    float3 p = position * scale;
    float3 dx = ddx(p), dy = ddy(p);

    float4 noise;
    [branch] if (max(weight.x, max(weight.y, weight.z)) > 0.999) // flat walls, floors and roofs only need the side they face
    {
        bool x = weight.x > 0.5, y = weight.y > 0.5;
        noise = CityNoiseGrad(x ? p.zy : y ? p.xz : p.xy,
                              x ? dx.zy : y ? dx.xz : dx.xy,
                              x ? dy.zy : y ? dy.xz : dy.xy);
    }
    else
    {
        noise = CityNoiseGrad(p.zy, dx.zy, dy.zy) * weight.x
              + CityNoiseGrad(p.xz, dx.xz, dy.xz) * weight.y
              + CityNoiseGrad(p.xy, dx.xy, dy.xy) * weight.z;
    }
    return noise;
}

// ---------------------------------------------------------------- Sky and haze

float3 SkyGradient(float3 direction)
{
    float height = max(direction.y, 0);
    float3 color = lerp(_SkyHorizon, _SkyMid, smoothstep(0.0, 0.22, height));
    color = lerp(color, _SkyTop, smoothstep(0.12, 0.75, height));

    float towardsSun = saturate(dot(direction, _MainLightPosition.xyz));
    return color + _HazeSun * (pow(towardsSun, 6) * 0.22 + pow(towardsSun, 60) * 0.35);
}

// Fades a colour into the haze. Every shader calls this last; Unity's own fog is not used.
float3 Haze(float3 color, float3 position)
{
    float3 view = position - _WorldSpaceCameraPos;
    float distance = length(view);
    view /= max(distance, 1e-3);

    float lowAir = exp(-max(position.y, 0) * _HazeParams.y); // the haze is thickest near the street
    float amount = (1 - exp(-max(distance - _HazeParams.z, 0) * _HazeParams.x * (0.35 + 0.65 * lowAir))) * _HazeParams.w;
    float towardsSun = pow(saturate(dot(view, _MainLightPosition.xyz)), 5);
    return lerp(color, _HazeColor + _HazeSun * towardsSun * 0.45, amount);
}

// ---------------------------------------------------------------- Light and shadow

// 1 = in the sun, 0.25 = under a cloud
float CloudShadow(float3 position, float3 lightDirection)
{
    float2 cloud = position.xz - lightDirection.xz / max(lightDirection.y, 0.2) * position.y;
    float cover = CityNoiseLod(cloud * 0.0042 + _CityTime * float2(0.0035, 0.0016)).r;
    return lerp(0.25, 1.0, smoothstep(0.24, 0.40, cover));
}

// Shadow map of the main light: 1 = lit, 0 = in shadow
float CityShadow(float3 position)
{
#if defined(_MAIN_LIGHT_SHADOWS) || defined(_MAIN_LIGHT_SHADOWS_CASCADE)
    float shadow = MainLightRealtimeShadow(TransformWorldToShadowCoord(position));
    return lerp(shadow, 1, GetMainLightShadowFade(position));
#else
    return 1;
#endif
}

float ScreenAO(float4 positionCS)
{
#if defined(_SCREEN_SPACE_OCCLUSION)
    return SampleAmbientOcclusion(GetNormalizedScreenSpaceUV(positionCS));
#else
    return 1;
#endif
}

struct ToonIn
{
    float3 albedo, normal, pos;
    float ao;
    float wrap; // 0 = normal light, above 0 lets it reach around edges
};

float3 Toon(ToonIn i, float shadow)
{
    float3 lightDirection = _MainLightPosition.xyz;

    // Two soft steps instead of a gradient: shade to half light, half light to full light
    float facing = dot(i.normal, lightDirection) * (1 - i.wrap) + i.wrap;
    float band = smoothstep(0.02, 0.16, facing) * 0.78 + smoothstep(0.42, 0.62, facing) * 0.22;
    float lit = band * shadow * CloudShadow(i.pos, lightDirection);

    float3 ambient = lerp(_ShadowTint, _SkyFill, saturate(i.normal.y * 0.5 + 0.5)) * lerp(0.55, 1, i.ao);
    float3 bounce = float3(1.0, 0.86, 0.70) * 0.10 * saturate(-i.normal.y + 0.3) * _MainLightColor.rgb; // off the ground
    return i.albedo * (ambient + bounce + _MainLightColor.rgb * lit * lerp(0.8, 1, i.ao));
}

// Clip position for shadow caster passes. bias (m) pushes the shape further away from the light.
float4 ShadowClip(float3 positionWS, float3 normalWS, float bias)
{
    float3 lightDirection = _MainLightPosition.xyz;
    float4 positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDirection) - lightDirection * bias);
#if UNITY_REVERSED_Z
    positionCS.z = min(positionCS.z, UNITY_NEAR_CLIP_VALUE);
#else
    positionCS.z = max(positionCS.z, UNITY_NEAR_CLIP_VALUE);
#endif
    return positionCS;
}
#endif
