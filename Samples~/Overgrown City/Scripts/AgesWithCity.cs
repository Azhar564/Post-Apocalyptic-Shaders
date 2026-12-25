using UnityEngine;

namespace PostApocalypticShaders.Samples
{
    /// <summary>Grows a plant, or lets a prop settle with the sinking street, as the city's overgrowth rises.</summary>
    [ExecuteAlways]
    public class AgesWithCity : MonoBehaviour
    {
        public CityMood city;
        [Tooltip("Overgrowth at which this plant starts to grow. Negative = always full size.")] public float growsAt = -1;
        [Tooltip("How far the ground sinks here (m)")] public float sink;
        public Vector3 restPosition, fullScale = Vector3.one;

        float last = -1;

        void OnEnable() => last = -1;

        void Update()
        {
            if (!city || Mathf.Approximately(last, city.overgrowth)) return;
            last = city.overgrowth;

            float sunk = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0.08f, 0.55f, last)); // same curve as in Ground.hlsl
            transform.localPosition = restPosition + Vector3.down * (sink * sunk);
            if (growsAt >= 0) Grow();
        }

        void Grow()
        {
            float grown = Mathf.Clamp01((last * 1.12f - growsAt) / 0.45f);
            grown = 1 - (1 - grown) * (1 - grown); // fast at first, then slower
            transform.localScale = fullScale * Mathf.Max(grown, 0.0001f);
            foreach (Transform child in transform) child.gameObject.SetActive(grown > 0.01f);
        }
    }
}
