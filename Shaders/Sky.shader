Shader "Overgrown/Sky"
{
    Properties { _Wisps ("High clouds", Range(0,1)) = 0.6 }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "Queue" = "Background" "RenderType" = "Background" "PreviewType" = "Skybox" }
        Cull Off ZWrite Off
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
            float3 _CloudLit, _CloudShade;
            struct V { float4 cs : SV_POSITION; float3 d : TEXCOORD0; };
            V vert(float4 p : POSITION) { V o; o.cs = TransformObjectToHClip(p.xyz); o.d = p.xyz; return o; }
            float4 frag(V i) : SV_Target
            {
                float3 d = normalize(i.d); float3 c = SkyGradient(d);
                float2 uv = d.xz / (max(d.y, 0) + 0.16) * 0.075 + _CityTime * float2(0.0006, 0.0003);
                float4 a = CityNoise(uv), b = CityNoise(uv * float2(3.1, 4.3) + a.rg * 0.05);
                float m = a.r * 0.55 + b.g * 0.45;                                       // torn, hard-edged scraps of cloud
                float w = smoothstep(0.60, 0.645, m) * smoothstep(0.10, 0.24, d.y) * _Wisps;
                float inner = smoothstep(0.64, 0.78, m);
                float s = saturate(dot(d, _MainLightPosition.xyz));
                float3 wc = lerp(_CloudShade * 1.05, _CloudLit, 0.55 + 0.45 * inner) + _HazeSun * pow(s, 8) * 0.4;
                c = lerp(c, wc, w * 0.85);
                float disc = smoothstep(0.9993, 0.9996, s); c += _MainLightColor.rgb * disc * 5;
                return float4(c, 1);
            }
            ENDHLSL
        }
    }
}
