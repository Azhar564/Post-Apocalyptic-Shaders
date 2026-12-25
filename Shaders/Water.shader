Shader "Overgrown/Water"
{
    Properties
    {
        _Shallow ("Shallow", Color) = (0.36,0.62,0.55,1) _Deep ("Deep", Color) = (0.08,0.27,0.34,1)
        _Rise ("Rises by (m)", Float) = 0.9
        _Falls0 ("Waterfall foot xz, radius", Vector) = (0,0,0,0) _Falls1 ("Waterfall foot xz, radius", Vector) = (0,0,0,0)
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent-100" "RenderType" = "Transparent" }
        Blend SrcAlpha OneMinusSrcAlpha ZWrite On
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #include "Overgrown.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            TEXTURE2D(_CityMirror); SAMPLER(sampler_CityMirror); float4x4 _CityMirrorVP; float _CityMirrorOn;
            CBUFFER_START(UnityPerMaterial)
            float4 _Shallow, _Deep, _Falls0, _Falls1; float _Rise;
            CBUFFER_END
            struct V { float4 cs : SV_POSITION; float3 ws : TEXCOORD0; float eye : TEXCOORD1; };
            V vert(float4 p : POSITION)
            {
                V o; o.ws = TransformObjectToWorld(p.xyz); o.ws.y -= _Rise * (1 - smoothstep(0.25, 0.6, _Overgrowth));
                float3 vs = TransformWorldToView(o.ws); o.eye = -vs.z; o.cs = TransformWViewToHClip(vs); return o;
            }
            float Ring(float3 p, float4 f, inout float2 slope)
            {
                if (f.z <= 0) return 0; float2 d = p.xz - f.xy; float r = length(d) + 1e-3; float k = exp(-r / f.z);
                float n = CityNoise(p.xz * 0.11).g; float w = sin(r * 5.5 - _CityTime * 6.0 + n * 5);
                slope += d / r * w * k * 0.12; return smoothstep(0.55, 0.9, w * 0.5 + 0.5 + k * 0.4) * smoothstep(0.08, 0.6, k) + smoothstep(0.62, 0.9, k + (n - 0.5) * 0.4);
            }
            float4 frag(V i) : SV_Target
            {
                float3 p = i.ws, v = normalize(_WorldSpaceCameraPos - p); float t = _CityTime;
                float2 s = (CityNoise(p.xz * 0.06 + t * 0.012).rg + CityNoise(p.xz * 0.17 - t * float2(0.017, 0.011)).gr - 1) * 0.055;
                float foam = max(Ring(p, _Falls0, s), Ring(p, _Falls1, s));
                float2 suv = i.cs.xy / _ScaledScreenParams.xy;
                float bed = LinearEyeDepth(SampleSceneDepth(suv), _ZBufferParams) - i.eye;
                float depth = bed * saturate(v.y * 1.4 + 0.08);
                float3 n = normalize(float3(s.x, 1, s.y)); float fres = 0.10 + 0.90 * pow(1 - saturate(dot(n, v)), 3.2);
                float3 r = reflect(-v, n); r.y = abs(r.y); float3 refl = SkyGradient(r);
                if (_CityMirrorOn > 0.5)
                {
                    // The mirror picture can be a frame old. Following the reflected ray out to the scenery instead of
                    // stopping at the water keeps the reflection still while the camera moves.
                    float3 surface = p + float3(s.x, 0, s.y) * min(i.eye * 0.35, 7);
                    float3 below = float3(_WorldSpaceCameraPos.x, 2 * p.y - _WorldSpaceCameraPos.y, _WorldSpaceCameraPos.z);
                    float4 q = mul(_CityMirrorVP, float4(surface + normalize(surface - below) * 35, 1)); float2 u = q.xy / q.w * 0.5 + 0.5;
                    refl = SAMPLE_TEXTURE2D(_CityMirror, sampler_CityMirror, saturate(u)).rgb;
                }
                float3 body = lerp(_Shallow.rgb, _Deep.rgb, smoothstep(0.02, 0.75, depth)) * (_SkyFill * 0.7 + _MainLightColor.rgb * 0.35);
                float3 c = lerp(body, refl, fres);
                float shore = 1 - smoothstep(0.0, 0.10, depth + (CityNoise(p.xz * 0.35 + t * 0.01).g - 0.5) * 0.12);
                foam = saturate(foam + shore * 0.55);
                c = lerp(c, float3(0.95, 0.98, 1.0) * (_SkyFill * 0.6 + _MainLightColor.rgb * 0.5), foam * 0.85);
                float sp = CityNoise(p.xz * 1.3 + t * 0.03).a * CityNoise(p.xz * 0.9 - t * 0.04).a;
                c += _MainLightColor.rgb * step(0.86, sp) * pow(saturate(dot(normalize(float3(r.x, r.y, r.z)), _MainLightPosition.xyz)), 24) * 1.5;
                return float4(Haze(c, p), saturate(lerp(smoothstep(-0.01, 0.16, depth) * 0.62, 1, saturate(fres * 1.1)) + foam) * smoothstep(-0.02, 0.03, bed));
            }
            ENDHLSL
        }
    }
}
