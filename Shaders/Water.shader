// Flood water that rises with the overgrowth, with ripples, foam and a real mirror picture (PuddleMirror.cs).
Shader "Overgrown/Water"
{
    Properties
    {
        _Shallow ("Shallow", Color) = (0.36,0.62,0.55,1)
        _Deep ("Deep", Color) = (0.08,0.27,0.34,1)
        _Rise ("Rises by (m)", Float) = 0.9
        _Falls0 ("Waterfall foot: x, z, radius", Vector) = (0,0,0,0)
        _Falls1 ("Waterfall foot: x, z, radius", Vector) = (0,0,0,0)
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent-100" "RenderType" = "Transparent" }
        Blend SrcAlpha OneMinusSrcAlpha
        ZWrite On
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Overgrown.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

            CBUFFER_START(UnityPerMaterial)
            float4 _Shallow, _Deep, _Falls0, _Falls1;
            float _Rise;
            CBUFFER_END

            // Set by PuddleMirror.cs
            TEXTURE2D(_CityMirror); SAMPLER(sampler_CityMirror);
            float4x4 _CityMirrorVP;
            float _CityMirrorOn;

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float eyeDepth    : TEXCOORD1;
            };

            Varyings vert(float4 position : POSITION)
            {
                Varyings o;
                o.positionWS = TransformObjectToWorld(position.xyz);
                o.positionWS.y -= _Rise * (1 - smoothstep(0.25, 0.6, _Overgrowth));
                float3 positionVS = TransformWorldToView(o.positionWS);
                o.eyeDepth = -positionVS.z;
                o.positionCS = TransformWViewToHClip(positionVS);
                return o;
            }

            // Rings that spread from the foot of a waterfall. Tilts the surface and returns the foam.
            float WaterfallRings(float3 position, float4 foot, inout float2 slope)
            {
                if (foot.z <= 0) return 0;
                float2 offset = position.xz - foot.xy;
                float radius = length(offset) + 1e-3, strength = exp(-radius / foot.z);
                float noise = CityNoise(position.xz * 0.11).g;
                float wave = sin(radius * 5.5 - _CityTime * 6.0 + noise * 5);
                slope += offset / radius * wave * strength * 0.12;

                float crests = smoothstep(0.55, 0.9, wave * 0.5 + 0.5 + strength * 0.4) * smoothstep(0.08, 0.6, strength);
                float splash = smoothstep(0.62, 0.9, strength + (noise - 0.5) * 0.4);
                return crests + splash;
            }

            float3 Reflection(float3 position, float2 slope, float eyeDepth, float3 skyDirection)
            {
                if (_CityMirrorOn < 0.5) return SkyGradient(skyDirection);

                // The mirror picture can be a frame old. Following the reflected ray out to the scenery instead of
                // stopping at the water keeps the reflection still while the camera moves.
                float3 surface = position + float3(slope.x, 0, slope.y) * min(eyeDepth * 0.35, 7);
                float3 mirroredCamera = float3(_WorldSpaceCameraPos.x, 2 * position.y - _WorldSpaceCameraPos.y, _WorldSpaceCameraPos.z);
                float4 inMirror = mul(_CityMirrorVP, float4(surface + normalize(surface - mirroredCamera) * 35, 1));
                float2 uv = inMirror.xy / inMirror.w * 0.5 + 0.5;
                return SAMPLE_TEXTURE2D(_CityMirror, sampler_CityMirror, saturate(uv)).rgb;
            }

            float4 frag(Varyings i) : SV_Target
            {
                float3 position = i.positionWS, view = normalize(_WorldSpaceCameraPos - position);
                float3 sunLight = _MainLightColor.rgb;
                float2 p = position.xz;

                // Two layers of noise that drift against each other make the ripples
                float2 slope = (CityNoise(p * 0.06 + _CityTime * 0.012).rg + CityNoise(p * 0.17 - _CityTime * float2(0.017, 0.011)).gr - 1) * 0.055;
                float foam = max(WaterfallRings(position, _Falls0, slope), WaterfallRings(position, _Falls1, slope));
                float3 normal = normalize(float3(slope.x, 1, slope.y));

                // Water between the surface and the ground behind it (m), along the view and straight down
                float along = LinearEyeDepth(SampleSceneDepth(i.positionCS.xy / _ScaledScreenParams.xy), _ZBufferParams) - i.eyeDepth;
                float depth = along * saturate(view.y * 1.4 + 0.08);

                float3 reflected = reflect(-view, normal);
                reflected.y = abs(reflected.y);
                float fresnel = 0.10 + 0.90 * pow(1 - saturate(dot(normal, view)), 3.2);
                float3 body = lerp(_Shallow.rgb, _Deep.rgb, smoothstep(0.02, 0.75, depth)) * (_SkyFill * 0.7 + sunLight * 0.35);
                float3 color = lerp(body, Reflection(position, slope, i.eyeDepth, reflected), fresnel);

                // Foam at the shore and around the waterfalls
                float shore = 1 - smoothstep(0.0, 0.10, depth + (CityNoise(p * 0.35 + _CityTime * 0.01).g - 0.5) * 0.12);
                foam = saturate(foam + shore * 0.55);
                color = lerp(color, float3(0.95, 0.98, 1.0) * (_SkyFill * 0.6 + sunLight * 0.5), foam * 0.85);

                // Glitter where the sun is reflected
                float sparkle = CityNoise(p * 1.3 + _CityTime * 0.03).a * CityNoise(p * 0.9 - _CityTime * 0.04).a;
                float sunGlare = pow(saturate(dot(normalize(reflected), _MainLightPosition.xyz)), 24);
                color += sunLight * step(0.86, sparkle) * sunGlare * 1.5;

                float opacity = lerp(smoothstep(-0.01, 0.16, depth) * 0.62, 1, saturate(fresnel * 1.1));
                float softEdge = smoothstep(-0.02, 0.03, along);
                return float4(Haze(color, position), saturate(opacity + foam) * softEdge);
            }
            ENDHLSL
        }
    }
}
