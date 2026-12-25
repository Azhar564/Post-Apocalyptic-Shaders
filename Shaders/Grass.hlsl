// Grass blades. Their colour comes from the ground below them, so grass and soil always match.
//
// Mesh format: all vertices of a blade are at its root.
//   POSITION   root of the blade
//   TEXCOORD0  x side (-1 or 1), y height along the blade 0..1, z width (m), w height (m)
//   TEXCOORD1  xy lean, z growth threshold, w random 0..1
#include "Overgrown.hlsl"
#include "GroundPaint.hlsl"
#include "Detail.hlsl"

CBUFFER_START(UnityPerMaterial)
float _Height, _WindAmount;
CBUFFER_END

struct Attributes
{
    float4 root  : POSITION;
    float4 blade : TEXCOORD0;
    float4 plant : TEXCOORD1;
};

struct Varyings
{
    float4 positionCS : SV_POSITION;
    float3 positionWS : TEXCOORD0;
    float2 blade      : TEXCOORD1;                  // x height along the blade, y random
    nointerpolation float4 tone : TEXCOORD2;        // rgb ground colour, a gust
    nointerpolation float sun   : TEXCOORD3;        // sun or shade, the same for the whole blade
};

Varyings vert(Attributes i)
{
    Varyings o;
    float3 root = TransformObjectToWorld(i.root.xyz);
    float side = i.blade.x, along = i.blade.y, width = i.blade.z, random = i.plant.w;
    float2 lean = i.plant.xy;
    float height = i.blade.w * _Height * Grow(i.plant.z);

    float cameraDistance = distance(root, _WorldSpaceCameraPos);
    float2 detail = Detail(random, cameraDistance * _DetailScale, float2(16, 34), float2(48, 78), 1.75, 1.7);
    height *= detail.x;
    width = width * detail.x * detail.y * (1 - along * along) * (1 + cameraDistance * 0.025); // pointed tip, wider far away

    // Blades turn towards the camera, each a little differently
    float3 right = normalize(cross(float3(0, 1, 0), _WorldSpaceCameraPos - root) + float3(lean.y, 0, -lean.x) * 0.4);
    float3 position = root + right * side * width + float3(0, height * along, 0);
    float3 bend = float3(lean.x, -0.25, lean.y) * height * 0.55 + Wind(root, _WindAmount * height * 0.55);
    position += bend * along * along;

    o.positionWS = position;
    o.blade = float2(along, random);
#ifdef PASS_FORWARD
    o.tone = float4(GrassColor(root.xz), Gust(root.xz));
    o.sun = CloudShadow(root, _MainLightPosition.xyz) * CityShadow(root + float3(0, 0.25, 0));
#else
    o.tone = 0;
    o.sun = 1;
#endif

#ifdef PASS_SHADOW
    o.positionCS = ShadowClip(position, 0, 0.02);
#else
    o.positionCS = TransformWorldToHClip(position);
#endif
    if (height < 0.01) o.positionCS = float4(0, 0, -10, 1); // too small to see: move it off screen
    return o;
}

float4 frag(Varyings i) : SV_Target
{
    float along = i.blade.x, random = i.blade.y, gust = i.tone.a;
    float3 ground = i.tone.rgb;

    // Dark at the root, bright at the tip
    float3 color = lerp(ground * 0.62, ground * 1.18 + float3(0.09, 0.09, 0.0), smoothstep(0.1, 1, along));
    color *= 0.88 + 0.26 * random;
    color = lerp(color, color * _FoliageWarm.rgb, _FoliageWarm.w * along);

    // Tips shine in strong gusts and against the sun
    float3 view = normalize(_WorldSpaceCameraPos - i.positionWS);
    float backlight = pow(saturate(dot(-view, _MainLightPosition.xyz)), 3);
    color += i.sun * along * along * (0.10 * smoothstep(0.55, 0.75, gust) + 0.40 * backlight) * float3(1, 1, 0.55);

    float3 light = lerp(_ShadowTint + _SkyFill * 0.35, _MainLightColor.rgb * 0.9 + _SkyFill * 0.35, i.sun);
    return float4(Haze(color * light, i.positionWS), 1);
}

float4 fragDepth(Varyings i) : SV_Target { return 0; }
float4 fragNormals(Varyings i) : SV_Target { return float4(0, 1, 0, 0); }
