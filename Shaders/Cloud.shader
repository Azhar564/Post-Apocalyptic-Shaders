// Big painted clouds on flat cards. The texture holds normals instead of colours, so the sun can light them at any time of day.
Shader "Overgrown/Cloud"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Cloud (rg normal, b relief, a cover)", 2D) = "white" {}
        _Drift ("Drift m/s", Float) = 1.2
        _Fade ("Sink into haze", Range(0,1)) = 0.35
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent-400" "RenderType" = "Transparent" }
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite Off
        Cull Off
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Overgrown.hlsl"

            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);

            CBUFFER_START(UnityPerMaterial)
            float _Drift, _Fade;
            CBUFFER_END

            struct Attributes
            {
                float4 position : POSITION;
                float2 uv       : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv         : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                float3 right      : TEXCOORD2; // the card's own right, in the world
            };

            Varyings vert(Attributes i)
            {
                Varyings o;
                o.right = normalize(TransformObjectToWorldDir(float3(1, 0, 0), false));
                o.positionWS = TransformObjectToWorld(i.position.xyz) + o.right * _CityTime * _Drift;
                o.positionCS = TransformWorldToHClip(o.positionWS);
                o.uv = i.uv;
                return o;
            }

            float4 frag(Varyings i) : SV_Target
            {
                float3 up = float3(0, 1, 0), lightDirection = _MainLightPosition.xyz;
                float3 view = normalize(i.positionWS - _WorldSpaceCameraPos);

                float2 boil = (CityNoise(i.uv * 1.3 + _CityTime * 0.0012).rg - 0.5) * 0.012; // the edges slowly change
                float4 cloud = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv + boil);
                cloud.a *= smoothstep(0.0, 0.05, i.uv.x) * smoothstep(1.0, 0.95, i.uv.x); // no hard edge at the sides of the card

                float3 normal;
                normal.xy = cloud.rg * 2 - 1;
                normal.z = sqrt(saturate(1 - dot(normal.xy, normal.xy)));
                float3 front = normalize(cross(i.right, up));
                if (dot(front, view) > 0) front = -front; // always light the side we see
                float facing = dot(normal.x * i.right + normal.y * up + normal.z * front, lightDirection);

                // Relief and height matter as much as the light, that gives the painted look
                float brightness = facing * 0.55 + (cloud.b - 0.5) * 0.85 + 0.42 + (i.uv.y - 0.45) * 0.35;
                float lit = smoothstep(0.26, 0.40, brightness) * 0.55 + smoothstep(0.52, 0.72, brightness) * 0.45;
                float3 color = lerp(_CloudShade, _CloudLit, lit);

                float towardsSun = saturate(dot(view, lightDirection));
                color += _HazeSun * pow(towardsSun, 7) * (0.35 + 0.9 * (1 - cloud.a)); // silver lining
                color = lerp(color, _HazeColor, _Fade * smoothstep(0.55, 0.08, i.uv.y));
                return float4(color, cloud.a);
            }
            ENDHLSL
        }
    }
}
