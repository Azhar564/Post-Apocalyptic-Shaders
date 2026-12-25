Shader "Overgrown/Foliage"
{
    Properties
    {
        [NoScaleOffset] _LeafAtlas ("Leaf atlas", 2D) = "white" {}
        _Deep ("Deep shade", Color) = (0.07,0.20,0.14,1)
        _Mid ("Shade", Color) = (0.15,0.36,0.13,1)
        _Light ("Light", Color) = (0.36,0.58,0.15,1)
        _Sun ("Sunlit", Color) = (0.70,0.80,0.24,1)
        _WindAmount ("Wind", Range(0,2)) = 1
        _CardScale ("Clump size", Range(0.3,2)) = 1
        [Toggle] _KeepDetail ("Never thin out with distance", Float) = 0
        [Toggle(_SOLID_SHADOW)] _SolidShadow ("Fast shadow: solid shapes instead of leaf outlines", Float) = 0
    }
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "TransparentCutout" "Queue" = "AlphaTest" }
        Cull Off
        Pass
        {
            Name "Forward" Tags { "LightMode" = "UniversalForward" }
            AlphaToMask On
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #define PASS_FORWARD
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fragment _ _SCREEN_SPACE_OCCLUSION
            #include "Foliage.hlsl"
            ENDHLSL
        }
        Pass
        {
            Name "ShadowCaster" Tags { "LightMode" = "ShadowCaster" }
            ZWrite On ColorMask 0
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment fragDepth
            #pragma shader_feature_local _ _SOLID_SHADOW
            #define PASS_SHADOW
            #include "Foliage.hlsl"
            ENDHLSL
        }
        Pass
        {
            Name "DepthOnly" Tags { "LightMode" = "DepthOnly" }
            ZWrite On ColorMask R
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment fragDepth
            
            #include "Foliage.hlsl"
            ENDHLSL
        }
        Pass
        {
            Name "DepthNormals" Tags { "LightMode" = "DepthNormals" }
            ZWrite On
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment fragNormals
            
            #include "Foliage.hlsl"
            ENDHLSL
        }
    }
}
