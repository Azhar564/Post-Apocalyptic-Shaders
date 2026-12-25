Shader "Overgrown/Waterfall"
{
    Properties { _Speed ("Speed", Float) = 1 }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Transparent" "RenderType" = "Transparent" }
        Blend SrcAlpha OneMinusSrcAlpha ZWrite Off Cull Off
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
            // uv: x across in metres, y metres fallen. color: r 0..1 across, g 0..1 down
            struct A { float4 p : POSITION; float2 uv : TEXCOORD0; float4 c : COLOR; };
            struct V { float4 cs : SV_POSITION; float3 ws : TEXCOORD0; float2 uv : TEXCOORD1; float4 c : COLOR; };
            V vert(A i)
            {
                V o; o.ws = TransformObjectToWorld(i.p.xyz) + Wind(TransformObjectToWorld(i.p.xyz), 0.18 * i.c.g * i.c.g);
                o.cs = TransformWorldToHClip(o.ws); o.uv = i.uv; o.c = i.c; return o;
            }
            float4 frag(V i) : SV_Target
            {
                float fall = sqrt(max(i.uv.y, 0) + 0.3) * 1.6, t = _CityTime * _Speed;                       // stretches as it speeds up
                float a = CityNoise(float2(i.uv.x * 0.33, fall * 0.10 - t * 0.33)).g, b = CityNoise(float2(i.uv.x * 0.95 + 0.4, fall * 0.17 - t * 0.52)).g;
                float n = a * 0.55 + b * 0.45, edge = min(i.c.r, 1 - i.c.r) * 2;
                float cover = smoothstep(0.02, 0.30, edge - (1 - n) * (0.18 + 0.55 * i.c.g) + 0.08);
                float on = smoothstep(0.55, 0.8, _Overgrowth);
                float white = smoothstep(0.50, 0.56, n) * 0.6 + smoothstep(0.66, 0.70, n) * 0.4 + smoothstep(0.85, 1, i.c.g) * 0.5;
                float sh = CityShadow(i.ws);
                float3 c = lerp(float3(0.50, 0.72, 0.84), 1, saturate(white)) * (_SkyFill * 0.75 + _MainLightColor.rgb * 0.55 * sh);
                return float4(Haze(c, i.ws), cover * on * lerp(0.62, 0.96, saturate(white)));
            }
            ENDHLSL
        }
    }
}
