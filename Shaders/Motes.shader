Shader "Overgrown/Motes"
{
    // Soft additive particles: pollen, mist at the foot of waterfalls and light shafts
    Properties { _Tint ("Tint", Color) = (1,0.95,0.7,1) [Enum(Dot,0,Mist,1,Petal,2,Dust,3,Glass,4)] _Kind ("Kind", Float) = 0 }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent+50" "RenderType" = "Transparent" }
        Blend One OneMinusSrcAlpha ZWrite Off Cull Off
        Pass
        {
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Overgrown.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            CBUFFER_START(UnityPerMaterial)
            float4 _Tint; float _Kind;
            CBUFFER_END
            struct A { float4 p : POSITION; float2 uv : TEXCOORD0; float4 c : COLOR; };
            struct V { float4 cs : SV_POSITION; float2 uv : TEXCOORD0; float4 c : COLOR; float3 ws : TEXCOORD1; float eye : TEXCOORD2; };
            V vert(A i) { V o; o.ws = TransformObjectToWorld(i.p.xyz); o.cs = TransformWorldToHClip(o.ws); o.uv = i.uv; o.c = i.c; o.eye = -TransformWorldToView(o.ws).z; return o; }
            float4 frag(V i) : SV_Target
            {
                float2 d = i.uv * 2 - 1; float r = length(d), a;
                float scene = LinearEyeDepth(SampleSceneDepth(i.cs.xy / _ScaledScreenParams.xy), _ZBufferParams);
                float on = (_Kind > 2.5 ? 1 : smoothstep(0.35, 0.8, _Overgrowth)) * saturate((i.eye - 0.4) * 1.5);
                float3 light = _SkyFill * 0.5 + _MainLightColor.rgb * 0.55;
                if (_Kind < 0.5) { a = smoothstep(1, 0.2, r) * i.c.a * on; return float4(_Tint.rgb * i.c.rgb * light * a, a * 0.2); }
                if (_Kind < 1.5) { a = smoothstep(1, 0, r) * (0.4 + 0.8 * CityNoise(i.uv * 0.12 + i.c.r).g) * i.c.a * _Tint.a * on * saturate((scene - i.eye) * 0.7); return float4(_Tint.rgb * (_HazeColor * 0.75 + _SkyFill * 0.35) * a, a); }
                if (_Kind > 3.5) { a = step(abs(d.x) * 1.3 + d.y * 0.6, 0.45) * step(-0.75, d.y) * i.c.a; return float4(_Tint.rgb * i.c.rgb * light * a, a * 0.7); } // glass shard
                if (_Kind > 2.5) { a = smoothstep(1, 0.1, r) * saturate(CityNoise(i.uv * 0.16 + i.c.r).g * 1.7 - 0.25) * i.c.a * _Tint.a * on * saturate((scene - i.eye) * 0.7); return float4(_Tint.rgb * light * a, a); } // dust
                a = step(d.x * d.x * 3.2 + d.y * d.y, 0.9) * i.c.a * on; return float4(_Tint.rgb * i.c.rgb * light * a, a);
            }
            ENDHLSL
        }
    }
}
