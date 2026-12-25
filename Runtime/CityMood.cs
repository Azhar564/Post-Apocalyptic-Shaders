using System;
using UnityEngine;

namespace PostApocalypticShaders
{
    /// <summary>
    /// One place for the whole look: drag Overgrowth and Dusk in the Inspector and every shader follows.
    /// While this is enabled it owns the sun light: rotation, colour and intensity come from the two moods.
    /// </summary>
    [ExecuteAlways, DefaultExecutionOrder(-50)]
    public class CityMood : MonoBehaviour
    {
        /// <summary>Everything that changes with the time of day.</summary>
        [Serializable]
        public class Mood
        {
            public Vector2 sunPitchYaw = new Vector2(42, 215);
            [ColorUsage(false, true)] public Color sun = Color.white;
            [ColorUsage(false, true)] public Color haze = Color.white;
            [ColorUsage(false, true), Tooltip("Added to the haze towards the sun")] public Color hazeSun = Color.white;
            [ColorUsage(false, true), Tooltip("Light in the shade")] public Color shadowTint = Color.gray;
            [ColorUsage(false, true), Tooltip("Light from the sky")] public Color skyFill = Color.gray;
            [ColorUsage(false, true)] public Color skyTop = Color.blue;
            [ColorUsage(false, true)] public Color skyMid = Color.cyan;
            [ColorUsage(false, true)] public Color skyHorizon = Color.white;
            [ColorUsage(false, true)] public Color cloudLit = Color.white;
            [ColorUsage(false, true)] public Color cloudShade = Color.gray;
            [Tooltip("Colour of sunlit leaves is multiplied by this")] public Color foliageTint = Color.white;
            [Range(0, 1)] public float foliageTintAmount;
            [Tooltip("x density, y height falloff, z start (m), w max")] public Vector4 hazeParams = new Vector4(0.0035f, 0.012f, 25, 0.9f);
            [Range(0, 2)] public float godRays = 0.5f;
        }

        [Range(0, 1), Tooltip("0 = city still lived in, 1 = fully reclaimed")] public float overgrowth = 1;
        [Range(0, 1), Tooltip("0 = blue noon, 1 = pink dusk")] public float dusk;
        [Tooltip("Speed of wind, water and clouds")] public float timeScale = 1;
        public Mood noon = new Mood(), evening = new Mood();
        [Tooltip("The scene's directional light. Its rotation, colour and intensity are set from Noon and Evening.")] public Light sun;
        [Tooltip("The Noise texture from this package")] public Texture2D noise;
        [Tooltip("Draws the god rays; switched off while the sun is out of view")] public Renderer godRaysScreen;

        // The plant meshes were thinned out for this view: 55 degrees high, LOD Bias 2
        const float DetailLodBias = 2;
        const float DetailViewHeight = 0.52057f; // tan(55 / 2)

        static readonly int
            Overgrowth = Shader.PropertyToID("_Overgrowth"), CityTime = Shader.PropertyToID("_CityTime"),
            CityNoise = Shader.PropertyToID("_CityNoise"), DetailScale = Shader.PropertyToID("_DetailScale"),
            ShadowTint = Shader.PropertyToID("_ShadowTint"), SkyFill = Shader.PropertyToID("_SkyFill"),
            SkyTop = Shader.PropertyToID("_SkyTop"), SkyMid = Shader.PropertyToID("_SkyMid"), SkyHorizon = Shader.PropertyToID("_SkyHorizon"),
            HazeColor = Shader.PropertyToID("_HazeColor"), HazeSun = Shader.PropertyToID("_HazeSun"), HazeParams = Shader.PropertyToID("_HazeParams"),
            CloudLit = Shader.PropertyToID("_CloudLit"), CloudShade = Shader.PropertyToID("_CloudShade"),
            FoliageWarm = Shader.PropertyToID("_FoliageWarm"), GodRays = Shader.PropertyToID("_GodRays");

        float time = 20;

        void OnEnable() => Apply();

        void OnValidate()
        {
            if (isActiveAndEnabled) Apply();
        }

        void LateUpdate()
        {
            if (Application.isPlaying) time += Time.deltaTime * timeScale;
            Apply();
        }

        /// <summary>Sends the current look to the sun and to all shaders. Runs every frame by itself.</summary>
        public void Apply()
        {
            float blend = Mathf.SmoothStep(0, 1, dusk);
            var view = Camera.main;

            Shader.SetGlobalFloat(Overgrowth, overgrowth);
            Shader.SetGlobalFloat(CityTime, time);
            Shader.SetGlobalTexture(CityNoise, noise);
            if (sun) ApplySun(blend);
            if (view) ApplyDetail(view);
            ApplyColors(blend);
            ApplyGodRays(blend, view);
        }

        void ApplySun(float k)
        {
            var pitchYaw = Vector2.Lerp(noon.sunPitchYaw, evening.sunPitchYaw, k);
            sun.transform.rotation = Quaternion.Euler(pitchYaw.x, pitchYaw.y, 0);
            sun.color = Color.LerpUnclamped(noon.sun, evening.sun, k);
            sun.intensity = 1; // brightness is part of the HDR colour
            sun.useColorTemperature = false;
        }

        // Plants thin out by how big they look, in step with their LOD Groups
        static void ApplyDetail(Camera view)
        {
            float viewHeight = Mathf.Tan(view.fieldOfView * 0.5f * Mathf.Deg2Rad);
            float lodBias = Mathf.Max(QualitySettings.lodBias, 0.01f);
            Shader.SetGlobalFloat(DetailScale, viewHeight / DetailViewHeight * DetailLodBias / lodBias);
        }

        void ApplyColors(float k)
        {
            Blend(ShadowTint, noon.shadowTint, evening.shadowTint, k);
            Blend(SkyFill, noon.skyFill, evening.skyFill, k);
            Blend(SkyTop, noon.skyTop, evening.skyTop, k);
            Blend(SkyMid, noon.skyMid, evening.skyMid, k);
            Blend(SkyHorizon, noon.skyHorizon, evening.skyHorizon, k);
            Blend(HazeColor, noon.haze, evening.haze, k);
            Blend(HazeSun, noon.hazeSun, evening.hazeSun, k);
            Blend(CloudLit, noon.cloudLit, evening.cloudLit, k);
            Blend(CloudShade, noon.cloudShade, evening.cloudShade, k);
            Shader.SetGlobalVector(HazeParams, Vector4.Lerp(noon.hazeParams, evening.hazeParams, k));

            // A plain vector: this tint was picked as shader values, not as a colour to convert
            Vector4 warm = Color.LerpUnclamped(noon.foliageTint, evening.foliageTint, k);
            warm.w = Mathf.Lerp(noon.foliageTintAmount, evening.foliageTintAmount, k);
            Shader.SetGlobalVector(FoliageWarm, warm);
        }

        static void Blend(int property, Color a, Color b, float k) => Shader.SetGlobalColor(property, Color.LerpUnclamped(a, b, k));

        void ApplyGodRays(float k, Camera view)
        {
            float facingSun = 0;
            if (sun && view)
            {
                float towardsSun = Vector3.Dot(view.transform.forward, -sun.transform.forward);
                facingSun = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0.15f, 0.65f, towardsSun));
            }
            float strength = Mathf.Lerp(noon.godRays, evening.godRays, k) * facingSun;
            Shader.SetGlobalFloat(GodRays, strength);
            if (godRaysScreen) godRaysScreen.enabled = strength > 0.001f;
        }
    }
}
