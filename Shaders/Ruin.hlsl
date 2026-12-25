// Ruin shader: buildings, vehicles, props and debris. This file ties the parts together:
//   RuinInput.hlsl   settings, vertex data, surface kinds
//   Glass.hlsl       window panes
//   Weathering.hlsl  peeling paint, rain streaks, rust, cracks, moss
#include "RuinInput.hlsl"
#include "Glass.hlsl"
#include "Weathering.hlsl"

Varyings vert(Attributes i)
{
    Varyings o;
    o.positionWS = TransformObjectToWorld(i.position.xyz);
    o.normalWS = TransformObjectToWorldNormal(i.normal);
    o.uv = i.uv;
    o.fate = i.fate;
    o.color = i.color;

    // A wall section that has broken off is hidden here; FacadeCollapse.cs shows its chunks instead
    bool canBreak = IsWall(i.color.a) && i.fate.x > 0 && i.fate.x < 1.5;
    if (canBreak && _Overgrowth > i.fate.x) o.positionWS = float3(0, -60, 0);

    // Weathering is painted from world positions, except on things that move
    o.patternPos = _Chunk > 0.5 ? i.origin : o.positionWS;
    o.patternNormal = _Chunk > 0.5 ? (i.fate.x < -0.5 ? i.before : i.normal) : o.normalWS;
    if (_Anchored > 0.5)
    {
        o.patternPos = mul(_Anchor, float4(o.positionWS, 1)).xyz;
        o.patternNormal = mul((float3x3)_Anchor, o.normalWS);
    }

#ifdef PASS_SHADOW
    o.positionCS = ShadowClip(o.positionWS, o.normalWS, 0);
#else
    o.positionCS = TransformWorldToHClip(o.positionWS);
#endif
    return o;
}

// Dark rooms behind the windows, lighter towards the opening
float3 ShadeRoom(float3 paint, float opening, float shadow)
{
    float3 color = paint * (0.35 + 0.65 * opening) * lerp(_ShadowTint, 1, 0.25);
    return color * (0.6 + 0.6 * shadow * saturate(opening));
}

float4 frag(Varyings i) : SV_Target
{
    ClipGlass(i);

    float3 p = i.positionWS, normal = normalize(i.normalWS), view = normalize(_WorldSpaceCameraPos - p);
    float shadow = CityShadow(p), ao = ScreenAO(i.positionCS);
    float3 patternNormal = normalize(i.patternNormal);
    float4 big = TriNoise(i.patternPos, patternNormal, 0.045), mid = TriNoise(i.patternPos, patternNormal, 0.21);

    float3 color = _Facade > 0.5 ? i.color.rgb : SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv).rgb;
    color *= _Color.rgb;

    if (IsRoom(i.color.a)) return float4(Haze(ShadeRoom(color, i.uv.y, shadow), p), 1);
    if (IsGlass(i.color.a)) return float4(Haze(ShadeGlass(i, normal, view, big, mid, shadow, ao), p), 1);

    Weather w = GetWeather(i, big, mid);
    FadeCarPaint(color, w);
    PeelPaint(color, w);
    float wet = RainStreaks(color, w);
    float rust = Rust(color, w, IsMetal(i.color.a), p.y);
    Cracks(color, w);
    float moss = Moss(color, w, normal, p.y, wet);

    ToonIn t;
    t.albedo = color;
    t.normal = normalize(normal + (mid.rgg - 0.5) * 0.25 * moss);
    t.pos = p;
    t.ao = ao;
    t.wrap = 0;
    float3 lit = Toon(t, shadow);

    if (_Rust > 0.5) // cars keep a little of their shine
    {
        float3 r = reflect(-view, normal);
        r.y = abs(r.y);
        float shine = 0.10 + 0.35 * pow(1 - saturate(dot(normal, view)), 4);
        lit = lerp(lit, SkyGradient(r), shine * (1 - moss) * (1 - rust) * (1 - 0.6 * w.age));
    }
    return float4(Haze(lit, p), 1);
}

float4 fragDepth(Varyings i) : SV_Target { ClipGlass(i); return 0; }
float4 fragNormals(Varyings i) : SV_Target { ClipGlass(i); return float4(normalize(i.normalWS), 0); }
