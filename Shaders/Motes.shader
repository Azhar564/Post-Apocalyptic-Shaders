// Particles without textures: every kind is a small shape drawn in the pixel shader.
// Colours are premultiplied, so an alpha below the brightness makes a particle glow.
Shader "Overgrown/Motes"
{
    Properties
    {
        _Tint ("Tint", Color) = (1,0.95,0.7,1)
        [Enum(Pollen,0,Mist,1,Petal,2,Dust,3,Glass,4)] _Kind ("Kind", Float) = 0
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent+50" "RenderType" = "Transparent" }
        Blend One OneMinusSrcAlpha
        ZWrite Off
        Cull Off
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Overgrown.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

            CBUFFER_START(UnityPerMaterial)
            float4 _Tint;
            float _Kind;
            CBUFFER_END

            #define POLLEN 0
            #define MIST   1
            #define PETAL  2
            #define DUST   3
            #define GLASS  4

            struct Attributes
            {
                float4 position : POSITION;
                float2 uv       : TEXCOORD0;
                float4 color    : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv         : TEXCOORD0;
                float4 color      : COLOR;
                float eyeDepth    : TEXCOORD1;
            };

            Varyings vert(Attributes i)
            {
                Varyings o;
                float3 position = TransformObjectToWorld(i.position.xyz);
                o.positionCS = TransformWorldToHClip(position);
                o.uv = i.uv;
                o.color = i.color;
                o.eyeDepth = -TransformWorldToView(position).z;
                return o;
            }

            // Fades out close to walls and the ground, so there is no hard line where they cross
            float SoftEdge(Varyings i)
            {
                float scene = LinearEyeDepth(SampleSceneDepth(i.positionCS.xy / _ScaledScreenParams.xy), _ZBufferParams);
                return saturate((scene - i.eyeDepth) * 0.7);
            }

            float4 frag(Varyings i) : SV_Target
            {
                int kind = round(_Kind);
                float2 d = i.uv * 2 - 1; // -1..1 from side to side
                float radius = length(d);

                float3 light = _SkyFill * 0.5 + _MainLightColor.rgb * 0.55;
                float3 color = _Tint.rgb * i.color.rgb * light;
                float nearCamera = saturate((i.eyeDepth - 0.4) * 1.5); // fades out before it touches the camera
                float reclaimed = smoothstep(0.35, 0.8, _Overgrowth);  // plants and water are not there from the start

                if (kind == POLLEN)
                {
                    float a = smoothstep(1, 0.2, radius) * i.color.a * reclaimed * nearCamera;
                    return float4(color * a, a * 0.2);
                }
                if (kind == MIST)
                {
                    float wisps = 0.4 + 0.8 * CityNoise(i.uv * 0.12 + i.color.r).g;
                    float a = smoothstep(1, 0, radius) * wisps * i.color.a * _Tint.a * reclaimed * nearCamera * SoftEdge(i);
                    return float4(_Tint.rgb * (_HazeColor * 0.75 + _SkyFill * 0.35) * a, a);
                }
                if (kind == PETAL)
                {
                    float a = step(d.x * d.x * 3.2 + d.y * d.y, 0.9) * i.color.a * reclaimed * nearCamera; // a narrow oval
                    return float4(color * a, a);
                }
                if (kind == DUST)
                {
                    float clumps = saturate(CityNoise(i.uv * 0.16 + i.color.r).g * 1.7 - 0.25);
                    float a = smoothstep(1, 0.1, radius) * clumps * i.color.a * _Tint.a * nearCamera * SoftEdge(i);
                    return float4(_Tint.rgb * light * a, a);
                }
                // GLASS: a small triangle
                float a = step(abs(d.x) * 1.3 + d.y * 0.6, 0.45) * step(-0.75, d.y) * i.color.a;
                return float4(color * a, a * 0.7);
            }
            ENDHLSL
        }
    }
}
