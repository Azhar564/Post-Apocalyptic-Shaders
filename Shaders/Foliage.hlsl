#include "Overgrown.hlsl"
#include "Detail.hlsl"
TEXTURE2D(_LeafAtlas); SAMPLER(sampler_LeafAtlas);
CBUFFER_START(UnityPerMaterial)
float4 _Deep, _Mid, _Light, _Sun;
float _WindAmount, _CardScale, _KeepDetail, _SolidShadow;
CBUFFER_END
// One quad per leaf clump, all four corners at its centre. uv0: corner xy, atlas cell, spin. uv1: size, growth threshold, random, ao.
// color: rgb tint (flowers) , a = how far it hangs (sway)
struct A { float4 p : POSITION; float3 n : NORMAL; float4 uv : TEXCOORD0; float4 uv1 : TEXCOORD1; float4 c : COLOR; };
struct V { float4 cs : SV_POSITION; float3 ws : TEXCOORD0; float3 n : TEXCOORD1; float4 uv : TEXCOORD2; float3 centre : TEXCOORD3; nointerpolation float2 light : TEXCOORD4; float4 c : COLOR; }; // light: shadow and clump tone, the same for the whole card

V vert(A i)
{
    V o; float3 c = TransformObjectToWorld(i.p.xyz);
    float grow = Grow(i.uv1.y);
    float3x3 m = (float3x3)GetObjectToWorldMatrix(); float s = length(m[1]);
    float size = i.uv1.x * grow * s * _CardScale;
    float d = distance(c, _WorldSpaceCameraPos);
    if (_KeepDetail < 0.5)
    {
        float far = d * _DetailScale / max(s, 0.01);
#ifdef PASS_SHADOW
        far = far < 48 ? 48 : 110; // shadows are cast by the next simpler mesh
#endif
        float2 detail = Detail(i.uv1.z, far, float2(28, 48), float2(75, 110), 1.42, 1.45);
        size *= detail.x * detail.y;
    }
#ifdef _SOLID_SHADOW
    size *= 0.72; // a full square covers more than a bunch of leaves
#endif
    size *= 1 + saturate((d - 40) / 160) * 0.35;
    c += Wind(c, _WindAmount * (0.05 + i.c.a * 0.55));
    float spin = i.uv.w + sin(_CityTime * 2.3 + i.uv1.z * 40) * 0.10; float sn, cn; sincos(spin, sn, cn);
    float2 k = mul(float2x2(cn, -sn, sn, cn), i.uv.xy) * size;
    float3 r = UNITY_MATRIX_V[0].xyz, u = UNITY_MATRIX_V[1].xyz;
    o.ws = c + r * k.x + u * k.y; o.centre = c;
    o.n = normalize(TransformObjectToWorldNormal(i.n)); o.c = i.c;
    float2 cell = float2(fmod(i.uv.z, 2), 1 - floor(i.uv.z / 2));
    o.uv = float4((i.uv.xy * 0.5 + 0.5 + cell) * 0.5, i.uv1.z, i.uv1.w); o.c.a = i.uv.z;
#ifdef PASS_FORWARD
    o.light = float2(CityShadow(c + o.n * 0.25) * CloudShadow(c, _MainLightPosition.xyz), CityNoiseLod(c.xz * 0.11 + c.y * 0.07).g - 0.5);
#else
    o.light = 0;
#endif
#ifdef PASS_SHADOW
    o.cs = ShadowClip(o.ws, 0, 0.05);
#else
    o.cs = TransformWorldToHClip(o.ws);
#endif
    if (size < 0.002) o.cs = float4(0, 0, -10, 1);
    return o;
}

float4 frag(V i) : SV_Target
{
    float4 a = SAMPLE_TEXTURE2D(_LeafAtlas, sampler_LeafAtlas, i.uv.xy);
    a.a = saturate((a.a - 0.45) / max(fwidth(a.a), 0.0001) + 0.5); clip(a.a - (_AlphaToMaskAvailable != 0 ? 0.1 : 0.5)); // without MSAA the soft rim would turn solid
    float3 l = _MainLightPosition.xyz, n = normalize(i.n), v = normalize(_WorldSpaceCameraPos - i.ws);
    float sh = i.light.x, clump = i.light.y;
    // One light value per clump gives brush-dab shapes instead of a gradient
    float nl = dot(n, l) * 0.62 + 0.38 + (i.uv.z - 0.5) * 0.34 + clump * 0.30 + (a.r - 0.5) * 0.42;
    float lit = nl * lerp(0.52, 1, sh) * lerp(0.62, 1, i.uv.w);
    float3 c = lerp(_Deep.rgb, _Mid.rgb, smoothstep(0.16, 0.24, lit));
    c = lerp(c, _Light.rgb, smoothstep(0.40, 0.48, lit)); c = lerp(c, _Sun.rgb, smoothstep(0.66, 0.74, lit) * sh);
    c = lerp(c, c * _FoliageWarm.rgb, _FoliageWarm.w * smoothstep(0.2, 0.7, lit));
    c *= lerp(0.94, 1.08, i.uv.z);
    bool flower = i.c.a > 1.5 && i.c.a < 2.5;
    if (flower) c = lerp(i.c.rgb * (0.65 + 0.45 * a.r), float3(1.0, 0.78, 0.22), a.g) * lerp(0.72, 1.12, saturate(sh + 0.1));
    float back = pow(saturate(dot(-v, l)), 3) * sh * (0.4 + 0.6 * a.r);
    c += (flower ? 0.1 : 0.28) * _Light.rgb * back;                                              // leaves glow against the sun
    float3 light = lerp(_ShadowTint * 1.05 + _SkyFill * 0.50, _MainLightColor.rgb * 0.88 + _SkyFill * 0.30, saturate(sh * 0.7 + lit * 0.45));
    return float4(Haze(c * light, i.ws), a.a);
}
#ifdef _SOLID_SHADOW
void fragDepth(V i) {} // nothing to cut out, so the GPU can skip hidden pixels early
#else
float4 fragDepth(V i) : SV_Target { clip(SAMPLE_TEXTURE2D(_LeafAtlas, sampler_LeafAtlas, i.uv.xy).a - 0.45); return 0; }
#endif
float4 fragNormals(V i) : SV_Target { clip(SAMPLE_TEXTURE2D(_LeafAtlas, sampler_LeafAtlas, i.uv.xy).a - 0.45); return float4(normalize(i.n), 0); }
