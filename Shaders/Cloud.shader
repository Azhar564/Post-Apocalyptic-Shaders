Shader "Overgrown/Cloud"
{
    Properties { [NoScaleOffset] _MainTex ("Cloud (rg normal, b relief, a cover)", 2D) = "white" {} _Drift ("Drift m/s", Float) = 1.2 _Fade ("Sink into haze", Range(0,1)) = 0.35 }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent-400" "RenderType" = "Transparent" }
        Cull Off ZWrite Off Blend SrcAlpha OneMinusSrcAlpha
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
            float3 _CloudLit, _CloudShade;
            struct A { float4 p : POSITION; float2 uv : TEXCOORD0; };
            struct V { float4 cs : SV_POSITION; float2 uv : TEXCOORD0; float3 ws : TEXCOORD1; float3 r : TEXCOORD2; float3 u : TEXCOORD3; };
            V vert(A i)
            {
                V o; o.r = normalize(TransformObjectToWorldDir(float3(1, 0, 0), false)); o.u = float3(0, 1, 0);
                o.ws = TransformObjectToWorld(i.p.xyz) + o.r * _CityTime * _Drift;
                o.cs = TransformWorldToHClip(o.ws); o.uv = i.uv; return o;
            }
            float4 frag(V i) : SV_Target
            {
                float2 wob = (CityNoise(i.uv * 1.3 + _CityTime * 0.0012).rg - 0.5) * 0.012;                 // edges slowly boil
                float4 t = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv + wob); t.a *= smoothstep(0.0, 0.05, i.uv.x) * smoothstep(1.0, 0.95, i.uv.x);
                float3 n; n.xy = t.rg * 2 - 1; n.z = sqrt(saturate(1 - dot(n.xy, n.xy)));
                float3 l = _MainLightPosition.xyz, f = normalize(cross(i.r, i.u)), v = normalize(i.ws - _WorldSpaceCameraPos);
                if (dot(f, v) > 0) f = -f;
                float nl = dot(n.x * i.r + n.y * i.u + n.z * f, l);
                float k = nl * 0.55 + (t.b - 0.5) * 0.85 + 0.42 + (i.uv.y - 0.45) * 0.35;
                float lit = smoothstep(0.26, 0.40, k) * 0.55 + smoothstep(0.52, 0.72, k) * 0.45;
                float3 c = lerp(_CloudShade, _CloudLit, lit);
                float s = saturate(dot(v, l));
                c += _HazeSun * pow(s, 7) * (0.35 + 0.9 * (1 - t.a)) ;                                       // silver lining near the sun
                c = lerp(c, _HazeColor, _Fade * smoothstep(0.55, 0.08, i.uv.y));
                return float4(c, t.a);
            }
            ENDHLSL
        }
    }
}
