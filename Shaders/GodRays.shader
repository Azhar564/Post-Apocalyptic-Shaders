// Light shafts from the sun, drawn as one triangle over the whole screen. CityMood.cs switches it off while the sun is out of view.
Shader "Overgrown/GodRays"
{
    Properties
    {
        _Strength ("Strength, on top of the mood", Range(0,2)) = 1
        _Length ("Length", Range(0.1,1)) = 0.75
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent+900" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        ZTest Always
        ZWrite Off
        Cull Off
        Blend One OneMinusSrcAlpha
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Overgrown.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

            CBUFFER_START(UnityPerMaterial)
            float _Strength, _Length;
            CBUFFER_END

            float _GodRays; // strength for this time of day, 0 while the sun is out of view (CityMood.cs)

            #define STEPS 16

            struct Varyings { float4 positionCS : SV_POSITION; nointerpolation float2 sun : TEXCOORD0; };

            Varyings vert(float4 position : POSITION) // corners are already in clip space
            {
                Varyings o;
                o.positionCS = float4(position.xy, UNITY_NEAR_CLIP_VALUE, 1);

                // Where the sun is, in the same 0..1 space as positionCS.xy / screen size
                float4 sun = mul(UNITY_MATRIX_VP, float4(_WorldSpaceCameraPos + _MainLightPosition.xyz * 1000, 1));
                o.sun = sun.xy / max(sun.w, 1e-4) * 0.5 + 0.5;
                #if UNITY_UV_STARTS_AT_TOP
                o.sun.y = 1 - o.sun.y;
                #endif
                return o;
            }

            bool IsSky(float depth)
            {
                #if UNITY_REVERSED_Z
                return depth < 0.00002;
                #else
                return depth > 0.99998;
                #endif
            }

            float4 frag(Varyings i) : SV_Target
            {
                float2 uv = i.positionCS.xy / _ScaledScreenParams.xy;

                // Walk towards the sun and count how much open sky there is on the way
                float2 stride = (i.sun - uv) * _Length / STEPS;
                float jitter = InterleavedGradientNoise(i.positionCS.xy, 0), open = 0, total = 0;
                for (int k = 0; k < STEPS; k++)
                {
                    float2 q = uv + stride * (k + jitter);
                    float weight = 1 - k / (float)STEPS;
                    total += weight;
                    if (all(q >= 0) && all(q <= 1) && IsSky(SampleSceneDepth(q))) open += weight;
                }

                float aspect = _ScreenParams.x / _ScreenParams.y;
                float glow = exp(-length((i.sun - uv) * float2(aspect, 1)) * 1.3);
                float air = lerp(0.18, 1, saturate(LinearEyeDepth(SampleSceneDepth(uv), _ZBufferParams) / 260)); // thin air close by
                float3 ray = open / total * (_HazeSun + _MainLightColor.rgb * 0.25) * glow * air * _GodRays * _Strength;
                return float4(ray, saturate(dot(ray, 0.15))); // alpha keeps bright areas from blowing out
            }
            ENDHLSL
        }
    }
}
