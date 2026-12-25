#include "Overgrown.hlsl"
#include "GroundPaint.hlsl"
#include "Detail.hlsl"
CBUFFER_START(UnityPerMaterial)
float _Height, _WindAmount;
CBUFFER_END
// Blade vertices sit at the root. uv0: side, up 0..1, width, height. uv1: lean xz, growth threshold, random
struct A { float4 p : POSITION; float4 uv : TEXCOORD0; float4 uv1 : TEXCOORD1; };
struct V { float4 cs : SV_POSITION; float3 ws : TEXCOORD0; float4 d : TEXCOORD1; float3 root : TEXCOORD2; nointerpolation float4 tone : TEXCOORD3; nointerpolation float cloud : TEXCOORD4; }; // tone: base colour, gust
V vert(A i)
{
    V o; float3 r = TransformObjectToWorld(i.p.xyz); float t = i.uv.y, h = i.uv.w * _Height * Grow(i.uv1.z);
    float3 right = normalize(cross(float3(0, 1, 0), _WorldSpaceCameraPos - r) + float3(i.uv1.y, 0, -i.uv1.x) * 0.4);
    float dist = distance(r, _WorldSpaceCameraPos);
    float2 detail = Detail(i.uv1.w, dist * _DetailScale, float2(16, 34), float2(48, 78), 1.75, 1.7); h *= detail.x;
    float3 p = r + right * i.uv.x * i.uv.z * detail.x * detail.y * (1 - t * t) * (1 + dist * 0.025) + float3(0, h * t, 0);
    p += (float3(i.uv1.x, -0.25, i.uv1.y) * h * 0.55 + Wind(r, _WindAmount * h * 0.55)) * t * t;
    o.ws = p; o.root = r; o.d = float4(t, i.uv1.w, i.uv.x, 0);
#ifdef PASS_FORWARD
    o.tone = float4(GrassColor(r.xz), CityNoiseLod(r.xz * 0.012 - _CityTime * float2(0.045, 0.02)).r); o.cloud = CloudShadow(r, _MainLightPosition.xyz) * CityShadow(r + float3(0, 0.25, 0));
#else
    o.tone = 0; o.cloud = 1;
#endif
#ifdef PASS_SHADOW
    o.cs = ShadowClip(p, 0, 0.02);
#else
    o.cs = TransformWorldToHClip(p);
#endif
    if (h < 0.01) o.cs = float4(0, 0, -10, 1);
    return o;
}
float4 frag(V i) : SV_Target
{
    float t = i.d.x; float3 l = _MainLightPosition.xyz;
    float3 base = i.tone.rgb;
    float3 c = lerp(base * 0.62, base * 1.18 + float3(0.09, 0.09, 0.0), smoothstep(0.1, 1, t)) * (0.88 + 0.26 * i.d.y);
    c = lerp(c, c * _FoliageWarm.rgb, _FoliageWarm.w * t);
    float sh = i.cloud; // sun or shade is the same for the whole blade
    float3 v = normalize(_WorldSpaceCameraPos - i.ws);
    float gust = i.tone.a;
    c += sh * t * t * (0.10 * smoothstep(0.55, 0.75, gust) + 0.40 * pow(saturate(dot(-v, l)), 3)) * float3(1, 1, 0.55); // gusts and backlight
    float3 light = lerp(_ShadowTint + _SkyFill * 0.35, _MainLightColor.rgb * 0.9 + _SkyFill * 0.35, sh);
    return float4(Haze(c * light, i.ws), 1);
}
float4 fragDepth(V i) : SV_Target { return 0; }
float4 fragNormals(V i) : SV_Target { return float4(0, 1, 0, 0); }
