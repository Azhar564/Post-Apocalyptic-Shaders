// Skybox: a painted gradient, torn scraps of high cloud and the sun.
Shader "Overgrown/Sky"
{
    Properties
    {
        _Wisps ("High clouds", Range(0,1)) = 0.6
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Background" "RenderType" = "Background" "PreviewType" = "Skybox" }
        Cull Off
        ZWrite Off
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Overgrown.hlsl"

            CBUFFER_START(UnityPerMaterial)
            float _Wisps;
            CBUFFER_END

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 direction  : TEXCOORD0;
            };

            Varyings vert(float4 position : POSITION)
            {
                Varyings o;
                o.positionCS = TransformObjectToHClip(position.xyz);
                o.direction = position.xyz;
                return o;
            }

            float4 frag(Varyings i) : SV_Target
            {
                float3 direction = normalize(i.direction);
                float3 color = SkyGradient(direction);
                float towardsSun = saturate(dot(direction, _MainLightPosition.xyz));

                // High clouds: two layers of noise, cut hard so they look torn
                float2 uv = direction.xz / (max(direction.y, 0) + 0.16) * 0.075 + _CityTime * float2(0.0006, 0.0003);
                float4 large = CityNoise(uv), small = CityNoise(uv * float2(3.1, 4.3) + large.rg * 0.05);
                float cloud = large.r * 0.55 + small.g * 0.45;
                float aboveHorizon = smoothstep(0.10, 0.24, direction.y);
                float cover = smoothstep(0.60, 0.645, cloud) * aboveHorizon * _Wisps;
                float thickness = smoothstep(0.64, 0.78, cloud);
                float3 cloudColor = lerp(_CloudShade * 1.05, _CloudLit, 0.55 + 0.45 * thickness) + _HazeSun * pow(towardsSun, 8) * 0.4;
                color = lerp(color, cloudColor, cover * 0.85);

                float sunDisc = smoothstep(0.9993, 0.9996, towardsSun);
                color += _MainLightColor.rgb * sunDisc * 5;
                return float4(color, 1);
            }
            ENDHLSL
        }
    }
}
