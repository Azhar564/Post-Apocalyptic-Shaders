// A flock that circles above the city. The vertex shader does all the flying, so the birds need no scripts.
//
// Mesh format: all birds in one mesh.
//   POSITION   a point of the bird's body (m), wings along x, nose along z
//   TEXCOORD0  x random per bird 0..1, y 0 = body, 1 = wing tip
//   TEXCOORD1  x radius of the circle (m), y height (m)
Shader "Overgrown/Bird"
{
    Properties
    {
        _Color ("Color", Color) = (0.95,0.96,0.98,1)
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Geometry" }
        Cull Off
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Overgrown.hlsl"

            CBUFFER_START(UnityPerMaterial)
            float4 _Color;
            CBUFFER_END

            struct Attributes
            {
                float4 position : POSITION;
                float2 bird     : TEXCOORD0;
                float2 orbit    : TEXCOORD1;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float flap        : TEXCOORD1;
            };

            Varyings vert(Attributes i)
            {
                Varyings o;
                float random = i.bird.x, wing = i.bird.y, radius = i.orbit.x, height = i.orbit.y;

                // Birds flap for a while, then glide
                float effort = smoothstep(-0.2, 0.5, sin(_CityTime * 0.6 + random * 20));
                float beat = _CityTime * (7 + random * 3) + random * 50;
                o.flap = sin(beat - wing * 0.8) * lerp(0.15, 1, effort) + 0.25;
                float3 body = i.position.xyz;
                body.y += o.flap * wing * abs(body.x) * 0.9;
                body.x *= 1 - 0.25 * abs(o.flap) * wing;

                // Where the bird is on its circle, and which way it faces there
                float angle = _CityTime * (3.2 / radius) * 2.2 + random * 6.283;
                float3 centre = float3(cos(angle) * radius, height + sin(angle * 2 + random * 9) * 2.5, sin(angle) * radius * 0.8);
                float3 forward = float3(-sin(angle), 0, cos(angle));
                float3 right = float3(cos(angle), 0.35, sin(angle)); // banks into the turn
                float3 up = float3(0, 1, 0);

                o.positionWS = TransformObjectToWorld(centre + right * body.x + up * body.y + forward * body.z);
                o.positionCS = TransformWorldToHClip(o.positionWS);
                return o;
            }

            float4 frag(Varyings i) : SV_Target
            {
                float3 light = _SkyFill * 0.8 + _MainLightColor.rgb * (0.45 + 0.2 * i.flap);
                return float4(Haze(_Color.rgb * light, i.positionWS), 1);
            }
            ENDHLSL
        }
    }
}
