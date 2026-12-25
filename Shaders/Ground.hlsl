#include "Overgrown.hlsl"
#include "GroundPaint.hlsl"
CBUFFER_START(UnityPerMaterial)
float _WaterLevel;
CBUFFER_END
struct A { float4 p : POSITION; float3 n : NORMAL; float2 uv : TEXCOORD0; float4 c : COLOR; }; // uv.x sink depth, c.r sidewalk
struct V { float4 cs : SV_POSITION; float3 ws : TEXCOORD0; float3 n : TEXCOORD1; float side : TEXCOORD2; };
V vert(A i)
{
    V o; o.ws = TransformObjectToWorld(i.p.xyz); o.ws.y -= i.uv.x * smoothstep(0.08, 0.55, _Overgrowth);
    o.n = normalize(lerp(float3(0, 1, 0), i.n, smoothstep(0.08, 0.55, _Overgrowth))); o.side = i.c.r;
#ifdef PASS_SHADOW
    o.cs = ShadowClip(o.ws, o.n, 0);
#else
    o.cs = TransformWorldToHClip(o.ws);
#endif
    return o;
}
float4 frag(V i) : SV_Target
{
    float3 p = i.ws; float2 q = p.xz; float g = _Overgrowth;
    float4 big = CityNoise(q * 0.028), mid = CityNoise(q * 0.17), fine = CityNoise(q * 0.9);
    float side = step(0.5, i.side);
    float3 road = float3(0.235, 0.245, 0.275) * (0.86 + 0.28 * mid.r) * (0.94 + 0.12 * fine.g);
    float paint = RoadPaint(q) * lerp(1, smoothstep(0.42, 0.50, mid.g * 0.6 + fine.g * 0.4 + 0.06), g);
    road = lerp(road, float3(0.86, 0.86, 0.82), paint * lerp(0.95, 0.75, g));
    float2 tile = frac(q / 0.9); float seam = step(tile.x, 0.05) + step(tile.y, 0.05);
    float3 pave = float3(0.60, 0.58, 0.55) * (0.90 + 0.16 * Hash21(floor(q / 0.9))) * (1 - 0.25 * saturate(seam));
    float3 col = lerp(road, pave, side);
    // Cracks open first, moss follows them, then meadow takes the rest
    float4 slab = CityNoise(q * 0.055 + (mid.rg - 0.5) * 0.02); float crack = 1 - slab.b;
    float open = smoothstep(0.35, 0.95, crack + (mid.g - 0.5) * 0.5) * saturate(g * 3);
    col = lerp(col, float3(0.15, 0.14, 0.12), open * 0.85);
    col = lerp(col, col * float3(1.12, 1.08, 0.94) + 0.03, g * 0.7);
    float tone = floor(slab.a * 4) / 4; col *= lerp(1, 0.88 + 0.22 * tone, g);
    float grass = GrassAmount(q);
    float m = grass * 0.95 + open * 0.32 + (mid.g - 0.5) * 0.45 + side * 0.05 - (1 - g) * 1.45;
    float moss = smoothstep(0.33, 0.37, m), rim = smoothstep(0.27, 0.33, m) - moss;
    col *= 1 - 0.30 * saturate(rim);
    float3 gc = GrassColor(q) * lerp(0.80, 1.05, smoothstep(0.35, 0.65, mid.r * 0.5 + fine.g * 0.5));
    col = lerp(col, gc, moss);
    float wet = smoothstep(_WaterLevel + 0.22, _WaterLevel + 0.02, p.y) * smoothstep(0.2, 0.6, g);
    col = lerp(col, col * float3(0.52, 0.56, 0.55), wet);
    ToonIn t; t.albedo = col; t.normal = normalize(i.n + float3(mid.r - 0.5, 0, mid.g - 0.5) * 0.25 * moss); t.pos = p; t.ao = ScreenAO(i.cs); t.wrap = 0.05;
    return float4(Haze(Toon(t, CityShadow(p)), p), 1);
}
float4 fragDepth(V i) : SV_Target { return 0; }
float4 fragNormals(V i) : SV_Target { return float4(normalize(i.n), 0); }
