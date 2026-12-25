using System;
using UnityEngine;

namespace PostApocalypticShaders
{
    /// <summary>One place for the whole look: drag Overgrowth and Dusk in the Inspector and every shader follows.</summary>
    [ExecuteAlways, DefaultExecutionOrder(-50)]
    public class CityMood : MonoBehaviour
    {
        [Serializable]
        public class Mood
        {
            public Vector2 sunPitchYaw = new Vector2(42, 215);
            [ColorUsage(false, true)] public Color sun = Color.white, haze = Color.white, hazeSun = Color.white;
            [ColorUsage(false, true)] public Color shadowTint = Color.gray, skyFill = Color.gray;
            [ColorUsage(false, true)] public Color skyTop = Color.blue, skyMid = Color.cyan, skyHorizon = Color.white;
            [ColorUsage(false, true)] public Color cloudLit = Color.white, cloudShade = Color.gray;
            public Color foliageTint = Color.white;
            [Range(0, 1)] public float foliageTintAmount;
            [Tooltip("x density, y height falloff, z start (m), w max")] public Vector4 hazeParams = new Vector4(0.0035f, 0.012f, 25, 0.9f);
            [Range(0, 2)] public float godRays = 0.5f;
        }

        [Range(0, 1), Tooltip("0 = city still lived in, 1 = fully reclaimed")] public float overgrowth = 1;
        [Range(0, 1), Tooltip("0 = blue noon, 1 = pink dusk")] public float dusk;
        [Tooltip("Speed of wind, water and clouds")] public float timeScale = 1;
        public Mood noon = new Mood(), evening = new Mood();
        public Light sun;
        public Texture2D noise;
        public Material godRays;
        [Tooltip("Draws the god rays; switched off while the sun is out of view")] public Renderer godRaysScreen;

        float time = 20;

        public void Apply()
        {
            var a = noon; var b = evening; float k = Mathf.SmoothStep(0, 1, dusk);
            Color C(Color x, Color y) => Color.LerpUnclamped(x, y, k);
            float facing = 0;
            if (sun)
            {
                var p = Vector2.Lerp(a.sunPitchYaw, b.sunPitchYaw, k);
                sun.transform.rotation = Quaternion.Euler(p.x, p.y, 0);
                sun.color = C(a.sun, b.sun); sun.intensity = 1; sun.useColorTemperature = false;
                var cam = Camera.main;
                if (cam)
                {
                    // Plants thin out by apparent distance, in step with their LOD Groups (made for a 55 degree view and LOD Bias 2)
                    Shader.SetGlobalFloat("_DetailScale", Mathf.Tan(cam.fieldOfView * 0.5f * Mathf.Deg2Rad) / 0.52057f * 2 / Mathf.Max(QualitySettings.lodBias, 0.01f));
                    var d = -sun.transform.forward; var v = cam.WorldToViewportPoint(cam.transform.position + d * 1000);
                    facing = v.z > 0 ? Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0.15f, 0.65f, Vector3.Dot(cam.transform.forward, d))) : 0;
                    Shader.SetGlobalVector("_SunOnScreen", new Vector4(v.x, v.y, facing, 0));
                }
            }
            Shader.SetGlobalFloat("_Overgrowth", overgrowth);
            Shader.SetGlobalFloat("_CityTime", time);
            Shader.SetGlobalTexture("_CityNoise", noise);
            Shader.SetGlobalColor("_ShadowTint", C(a.shadowTint, b.shadowTint)); Shader.SetGlobalColor("_SkyFill", C(a.skyFill, b.skyFill));
            Shader.SetGlobalColor("_SkyTop", C(a.skyTop, b.skyTop)); Shader.SetGlobalColor("_SkyMid", C(a.skyMid, b.skyMid)); Shader.SetGlobalColor("_SkyHorizon", C(a.skyHorizon, b.skyHorizon));
            Shader.SetGlobalColor("_HazeColor", C(a.haze, b.haze)); Shader.SetGlobalColor("_HazeSun", C(a.hazeSun, b.hazeSun));
            Shader.SetGlobalColor("_CloudLit", C(a.cloudLit, b.cloudLit)); Shader.SetGlobalColor("_CloudShade", C(a.cloudShade, b.cloudShade));
            var f = C(a.foliageTint, b.foliageTint); f.a = Mathf.Lerp(a.foliageTintAmount, b.foliageTintAmount, k); Shader.SetGlobalVector("_FoliageWarm", f);
            Shader.SetGlobalVector("_HazeParams", Vector4.Lerp(a.hazeParams, b.hazeParams, k));
            float rays = Mathf.Lerp(a.godRays, b.godRays, k);
            if (godRays) godRays.SetFloat("_Strength", rays);
            if (godRaysScreen) godRaysScreen.enabled = rays * facing > 0.001f;
        }

        void LateUpdate()
        {
            if (Application.isPlaying) time += Time.deltaTime * timeScale;
            Apply();
        }

        void OnEnable() => Apply();
        void OnValidate() => Apply();
    }
}
