// Street and sidewalk. The asphalt cracks, moss follows the cracks, then meadow takes over and low spots get wet.
//
// Mesh format:
//   TEXCOORD0  x how far this spot sinks as the city is reclaimed (m)
//   COLOR      r 1 = sidewalk, 0 = road
#include "Overgrown.hlsl"
#include "GroundPaint.hlsl"

CBUFFER_START(UnityPerMaterial)
float _WaterLevel;
CBUFFER_END

struct Attributes
{
    float4 position : POSITION;
    float3 normal   : NORMAL;
    float2 sink     : TEXCOORD0;
    float4 color    : COLOR;
};

struct Varyings
{
    float4 positionCS : SV_POSITION;
    float3 positionWS : TEXCOORD0;
    float3 normalWS   : TEXCOORD1;
    float sidewalk    : TEXCOORD2;
};

Varyings vert(Attributes i)
{
    Varyings o;
    float sunk = smoothstep(0.08, 0.55, _Overgrowth); // AgesWithCity.cs lowers the props with the same curve
    o.positionWS = TransformObjectToWorld(i.position.xyz);
    o.positionWS.y -= i.sink.x * sunk;
    o.normalWS = normalize(lerp(float3(0, 1, 0), i.normal, sunk));
    o.sidewalk = i.color.r;
#ifdef PASS_SHADOW
    o.positionCS = ShadowClip(o.positionWS, o.normalWS, 0);
#else
    o.positionCS = TransformWorldToHClip(o.positionWS);
#endif
    return o;
}

float3 Asphalt(float2 p, float4 medium, float4 fine)
{
    float3 color = float3(0.235, 0.245, 0.275) * (0.86 + 0.28 * medium.r) * (0.94 + 0.12 * fine.g);
    float worn = smoothstep(0.42, 0.50, medium.g * 0.6 + fine.g * 0.4 + 0.06); // road markings wear off in patches
    float paint = RoadPaint(p) * lerp(1, worn, _Overgrowth);
    return lerp(color, float3(0.86, 0.86, 0.82), paint * lerp(0.95, 0.75, _Overgrowth));
}

float3 Paving(float2 p)
{
    float2 slab = p / 0.9, inSlab = frac(slab);
    float seam = step(inSlab.x, 0.05) + step(inSlab.y, 0.05);
    return float3(0.60, 0.58, 0.55) * (0.90 + 0.16 * Hash21(floor(slab))) * (1 - 0.25 * saturate(seam));
}

float4 frag(Varyings i) : SV_Target
{
    float3 position = i.positionWS;
    float2 p = position.xz;
    float age = _Overgrowth, sidewalk = step(0.5, i.sidewalk);
    float4 medium = CityNoise(p * 0.17), fine = CityNoise(p * 0.9);

    float3 color = lerp(Asphalt(p, medium, fine), Paving(p), sidewalk);

    // Cracks open first and show dark soil
    float4 plates = CityNoise(p * 0.055 + (medium.rg - 0.5) * 0.02);
    float crack = smoothstep(0.35, 0.95, (1 - plates.b) + (medium.g - 0.5) * 0.5) * saturate(age * 3);
    color = lerp(color, float3(0.15, 0.14, 0.12), crack * 0.85);

    // Sun-bleached, and every broken plate in a slightly different tone
    color = lerp(color, color * float3(1.12, 1.08, 0.94) + 0.03, age * 0.7);
    color *= lerp(1, 0.88 + 0.22 * (floor(plates.a * 4) / 4), age);

    // Moss follows the cracks, then meadow takes the rest. A dark rim separates it from the road.
    float growth = GrassAmount(p) * 0.95 + crack * 0.32 + (medium.g - 0.5) * 0.45 + sidewalk * 0.05 - (1 - age) * 1.45;
    float moss = smoothstep(0.33, 0.37, growth), rim = smoothstep(0.27, 0.33, growth) - moss;
    color *= 1 - 0.30 * saturate(rim);
    float3 green = GrassColor(p) * lerp(0.80, 1.05, smoothstep(0.35, 0.65, medium.r * 0.5 + fine.g * 0.5));
    color = lerp(color, green, moss);

    // Darker near the water line
    float wet = smoothstep(_WaterLevel + 0.22, _WaterLevel + 0.02, position.y) * smoothstep(0.2, 0.6, age);
    color = lerp(color, color * float3(0.52, 0.56, 0.55), wet);

    ToonIn t;
    t.albedo = color;
    t.normal = normalize(i.normalWS + float3(medium.r - 0.5, 0, medium.g - 0.5) * 0.25 * moss);
    t.pos = position;
    t.ao = ScreenAO(i.positionCS);
    t.wrap = 0.05;
    return float4(Haze(Toon(t, CityShadow(position)), position), 1);
}

float4 fragDepth(Varyings i) : SV_Target { return 0; }
float4 fragNormals(Varyings i) : SV_Target { return float4(normalize(i.normalWS), 0); }
