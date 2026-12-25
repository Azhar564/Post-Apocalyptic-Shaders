// Ivy, tree leaves and flowers. Every clump of leaves is one quad that turns to face the camera.
//
// Mesh format: four vertices per clump, all at the centre of the clump.
//   POSITION   centre of the clump
//   NORMAL     which way the plant faces here, used for the light
//   TEXCOORD0  xy corner of the quad (-1 or 1), z atlas cell 0..3 (cell 2 is the flower), w rotation in radians
//   TEXCOORD1  x size (m), y growth threshold, z random 0..1, w how open this spot is (1 = not shaded by the plant)
//   COLOR      rgb flower colour, a how far it hangs down and sways, 0..1
#include "Overgrown.hlsl"
#include "Detail.hlsl"

TEXTURE2D(_LeafAtlas); SAMPLER(sampler_LeafAtlas); // 2 x 2 cells. r brush strokes, g flower centre, a shape

CBUFFER_START(UnityPerMaterial)
float4 _Deep, _Mid, _Light, _Sun;
float _WindAmount, _CardScale, _KeepDetail, _SolidShadow;
CBUFFER_END

struct Attributes
{
    float4 centre : POSITION;
    float3 normal : NORMAL;
    float4 card   : TEXCOORD0;
    float4 plant  : TEXCOORD1;
    float4 color  : COLOR;
};

struct Varyings
{
    float4 positionCS : SV_POSITION;
    float3 positionWS : TEXCOORD0;
    float3 normalWS   : TEXCOORD1;
    float4 uv         : TEXCOORD2;                 // xy atlas, z random, w openness
    nointerpolation float2 light : TEXCOORD3;      // x sun or shadow, y brightness of the clump; the same for the whole quad
    float4 color      : COLOR;                     // rgb flower colour, a atlas cell
};

// Size of a clump after growing and thinning out with distance
float ClumpSize(Attributes i, float3 centre)
{
    float objectScale = length(((float3x3)GetObjectToWorldMatrix())[1]);
    float cameraDistance = distance(centre, _WorldSpaceCameraPos);
    float size = i.plant.x * Grow(i.plant.y) * objectScale * _CardScale;

    if (_KeepDetail < 0.5)
    {
        float apparent = cameraDistance * _DetailScale / max(objectScale, 0.01);
#ifdef PASS_SHADOW
        apparent = apparent < 48 ? 48 : 110; // shadows are cast by the next simpler mesh
#endif
        float2 detail = Detail(i.plant.z, apparent, float2(28, 48), float2(75, 110), 1.42, 1.45);
        size *= detail.x * detail.y;
    }
#ifdef _SOLID_SHADOW
    size *= 0.72; // a full square covers more than a bunch of leaves
#endif
    return size * (1 + saturate((cameraDistance - 40) / 160) * 0.35); // slightly bigger far away, to keep walls covered
}

Varyings vert(Attributes i)
{
    Varyings o;
    float3 centre = TransformObjectToWorld(i.centre.xyz);
    float size = ClumpSize(i, centre);
    centre += Wind(centre, _WindAmount * (0.05 + i.color.a * 0.55));

    // Build the quad in the camera's plane, with a little flutter
    float angle = i.card.w + sin(_CityTime * 2.3 + i.plant.z * 40) * 0.10, sine, cosine;
    sincos(angle, sine, cosine);
    float2 corner = mul(float2x2(cosine, -sine, sine, cosine), i.card.xy) * size;
    float3 cameraRight = UNITY_MATRIX_V[0].xyz, cameraUp = UNITY_MATRIX_V[1].xyz;
    o.positionWS = centre + cameraRight * corner.x + cameraUp * corner.y;
    o.normalWS = normalize(TransformObjectToWorldNormal(i.normal));

    float2 cell = float2(fmod(i.card.z, 2), 1 - floor(i.card.z / 2));
    o.uv = float4((i.card.xy * 0.5 + 0.5 + cell) * 0.5, i.plant.z, i.plant.w);
    o.color = float4(i.color.rgb, i.card.z);

#ifdef PASS_FORWARD
    o.light.x = CityShadow(centre + o.normalWS * 0.25) * CloudShadow(centre, _MainLightPosition.xyz);
    o.light.y = CityNoiseLod(centre.xz * 0.11 + centre.y * 0.07).g - 0.5;
#else
    o.light = 0;
#endif

#ifdef PASS_SHADOW
    o.positionCS = ShadowClip(o.positionWS, 0, 0.05);
#else
    o.positionCS = TransformWorldToHClip(o.positionWS);
#endif
    if (size < 0.002) o.positionCS = float4(0, 0, -10, 1); // too small to see: move it off screen
    return o;
}

float4 frag(Varyings i) : SV_Target
{
    float4 leaf = SAMPLE_TEXTURE2D(_LeafAtlas, sampler_LeafAtlas, i.uv.xy);

    // Sharpen the edge to one pixel for MSAA. Without MSAA the soft rim would turn solid, so cut in the middle of it.
    float alpha = saturate((leaf.a - 0.45) / max(fwidth(leaf.a), 0.0001) + 0.5);
    clip(alpha - (_AlphaToMaskAvailable != 0 ? 0.1 : 0.5));

    float3 lightDirection = _MainLightPosition.xyz, normal = normalize(i.normalWS);
    float3 view = normalize(_WorldSpaceCameraPos - i.positionWS);
    float random = i.uv.z, openness = i.uv.w, sun = i.light.x, clump = i.light.y;

    // One light value per clump, broken up by brush strokes, gives dabs of paint instead of a gradient
    float lit = dot(normal, lightDirection) * 0.62 + 0.38
              + (random - 0.5) * 0.34 + clump * 0.30 + (leaf.r - 0.5) * 0.42;
    lit = lit * lerp(0.52, 1, sun) * lerp(0.62, 1, openness);

    float3 color = lerp(_Deep.rgb, _Mid.rgb, smoothstep(0.16, 0.24, lit));
    color = lerp(color, _Light.rgb, smoothstep(0.40, 0.48, lit));
    color = lerp(color, _Sun.rgb, smoothstep(0.66, 0.74, lit) * sun);
    color = lerp(color, color * _FoliageWarm.rgb, _FoliageWarm.w * smoothstep(0.2, 0.7, lit));
    color *= lerp(0.94, 1.08, random);

    bool flower = i.color.a > 1.5 && i.color.a < 2.5;
    if (flower)
    {
        float3 petals = i.color.rgb * (0.65 + 0.45 * leaf.r), heart = float3(1.0, 0.78, 0.22);
        color = lerp(petals, heart, leaf.g) * lerp(0.72, 1.12, saturate(sun + 0.1));
    }

    // Leaves glow when the sun is behind them
    float backlight = pow(saturate(dot(-view, lightDirection)), 3) * sun * (0.4 + 0.6 * leaf.r);
    color += (flower ? 0.1 : 0.28) * _Light.rgb * backlight;

    float3 shade = _ShadowTint * 1.05 + _SkyFill * 0.50;
    float3 sunlight = _MainLightColor.rgb * 0.88 + _SkyFill * 0.30;
    float3 light = lerp(shade, sunlight, saturate(sun * 0.7 + lit * 0.45));
    return float4(Haze(color * light, i.positionWS), alpha);
}

void ClipLeaf(Varyings i) { clip(SAMPLE_TEXTURE2D(_LeafAtlas, sampler_LeafAtlas, i.uv.xy).a - 0.45); }

#ifdef _SOLID_SHADOW
void fragDepth(Varyings i) {} // nothing to cut out, so the GPU can skip hidden pixels early
#else
float4 fragDepth(Varyings i) : SV_Target { ClipLeaf(i); return 0; }
#endif

float4 fragNormals(Varyings i) : SV_Target { ClipLeaf(i); return float4(normalize(i.normalWS), 0); }
