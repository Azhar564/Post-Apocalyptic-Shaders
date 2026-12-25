Shader "Overgrown/Bird"
{
    Properties { _Color ("Color", Color) = (0.95,0.96,0.98,1) }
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
            // Birds circle the crossing in the vertex shader. position = body-space shape, uv0: phase, wing 0..1, uv1: orbit radius, height
            struct A { float4 p : POSITION; float2 uv : TEXCOORD0; float2 uv1 : TEXCOORD1; };
            struct V { float4 cs : SV_POSITION; float3 ws : TEXCOORD0; float up : TEXCOORD1; };
            V vert(A i)
            {
                float a = _CityTime * (3.2 / i.uv1.x) * 2.2 + i.uv.x * 6.283, f = _CityTime * (7 + i.uv.x * 3) + i.uv.x * 50;
                float glide = smoothstep(-0.2, 0.5, sin(_CityTime * 0.6 + i.uv.x * 20)); float flap = sin(f - i.uv.y * 0.8) * lerp(0.15, 1, glide) + 0.25;
                float3 b = i.p.xyz; b.y += flap * i.uv.y * abs(b.x) * 0.9; b.x *= 1 - 0.25 * abs(flap) * i.uv.y;
                float3 fw = float3(-sin(a), 0, cos(a)), rt = float3(cos(a), 0.35, sin(a)), up = float3(0, 1, 0);
                float3 c = float3(cos(a) * i.uv1.x, i.uv1.y + sin(a * 2 + i.uv.x * 9) * 2.5, sin(a) * i.uv1.x * 0.8);
                V o; o.ws = TransformObjectToWorld(c + rt * b.x + up * b.y + fw * b.z); o.up = flap; o.cs = TransformWorldToHClip(o.ws); return o;
            }
            float4 frag(V i) : SV_Target { return float4(Haze(_Color.rgb * (_SkyFill * 0.8 + _MainLightColor.rgb * (0.45 + 0.2 * i.up)), i.ws), 1); }
            ENDHLSL
        }
    }
}
