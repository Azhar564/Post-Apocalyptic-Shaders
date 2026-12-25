// Ruin shader: material settings, vertex data and surface kinds.
#include "Overgrown.hlsl"

TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);

CBUFFER_START(UnityPerMaterial)
float4 _BaseMap_ST, _Color;
float4x4 _Anchor;       // where a moving object is now -> where its weathering was painted (WeatheringAnchor.cs)
float _Moss, _Rust, _Grime;
float _Facade;          // 1 = generated building, painted by vertex colour
float _Chunk;           // 1 = broken piece of a facade (FacadeCollapse.cs)
float _Anchored;        // 1 = _Anchor is in use
CBUFFER_END

struct Attributes
{
    float4 position : POSITION;
    float3 normal   : NORMAL;
    float2 uv       : TEXCOORD0;
    float2 fate     : TEXCOORD1; // facade: x overgrowth at which it breaks (-1 = merged rubble), y random seed
    float3 origin   : TEXCOORD2; // chunk: where this point sat in its wall
    float3 before   : TEXCOORD3; // merged rubble only: which way this point faced in its wall
    float4 color    : COLOR;     // facade: rgb paint, a surface kind (see below)
};

struct Varyings
{
    float4 positionCS    : SV_POSITION;
    float3 positionWS    : TEXCOORD0;
    float3 normalWS      : TEXCOORD1;
    float2 uv            : TEXCOORD2;
    float2 fate          : TEXCOORD3;
    float3 patternPos    : TEXCOORD4; // weathering is painted from here, so it sticks to things that move
    float3 patternNormal : TEXCOORD5;
    float4 color         : COLOR;
};

// Facade surface kinds, stored in vertex colour alpha: 1 wall, .66 glass, .33 room interior, 0 metal
bool IsWall(float kind)  { return _Facade > 0.5 && kind > 0.8; }
bool IsGlass(float kind) { return _Facade > 0.5 && kind > 0.5 && kind < 0.8; }
bool IsRoom(float kind)  { return _Facade > 0.5 && kind > 0.2 && kind < 0.5; }
bool IsMetal(float kind) { return _Facade > 0.5 && kind < 0.2; }
