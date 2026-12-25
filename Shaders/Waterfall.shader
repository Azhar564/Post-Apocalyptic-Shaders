// Water running out of broken buildings. It appears once the city is about half reclaimed.
//
// Mesh format: a strip that follows the water down.
//   TEXCOORD0  x across (m), y how far the water has fallen (m)
//   COLOR      r across 0..1, g down 0..1
Shader "Overgrown/Waterfall"
{
    Properties
    {
        _Speed ("Speed", Float) = 1
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent" "RenderType" = "Transparent" }
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite Off
        Cull Off
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #include "Overgrown.hlsl"

            CBUFFER_START(UnityPerMaterial)
            float _Speed;
            CBUFFER_END

            struct Attributes
            {
                float4 position : POSITION;
                float2 metres   : TEXCOORD0;
                float4 color    : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float2 metres     : TEXCOORD1;
                float2 strip      : TEXCOORD2; // x across, y down, both 0..1
            };

            Varyings vert(Attributes i)
            {
                Varyings o;
                float down = i.color.g;
                float3 position = TransformObjectToWorld(i.position.xyz);
                o.positionWS = position + Wind(position, 0.18 * down * down); // the wind only reaches the lower part
                o.positionCS = TransformWorldToHClip(o.positionWS);
                o.metres = i.metres;
                o.strip = i.color.rg;
                return o;
            }

            float4 frag(Varyings i) : SV_Target
            {
                float across = i.strip.x, down = i.strip.y, time = _CityTime * _Speed;

                // Falling water speeds up, so the pattern stretches on the way down
                float fallen = sqrt(max(i.metres.y, 0) + 0.3) * 1.6;
                float broad = CityNoise(float2(i.metres.x * 0.33, fallen * 0.10 - time * 0.33)).g;
                float narrow = CityNoise(float2(i.metres.x * 0.95 + 0.4, fallen * 0.17 - time * 0.52)).g;
                float streaks = broad * 0.55 + narrow * 0.45;

                // Ragged sides, more so towards the bottom
                float toEdge = min(across, 1 - across) * 2;
                float cover = smoothstep(0.02, 0.30, toEdge - (1 - streaks) * (0.18 + 0.55 * down) + 0.08);
                float running = smoothstep(0.55, 0.8, _Overgrowth);

                float white = smoothstep(0.50, 0.56, streaks) * 0.6 + smoothstep(0.66, 0.70, streaks) * 0.4 + smoothstep(0.85, 1, down) * 0.5;
                white = saturate(white);
                float3 light = _SkyFill * 0.75 + _MainLightColor.rgb * 0.55 * CityShadow(i.positionWS);
                float3 color = lerp(float3(0.50, 0.72, 0.84), 1, white) * light;
                return float4(Haze(color, i.positionWS), cover * running * lerp(0.62, 0.96, white));
            }
            ENDHLSL
        }
    }
}
