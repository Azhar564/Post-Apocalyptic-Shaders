using System;
using System.Collections;
using UnityEngine;

namespace PostApocalypticShaders
{
    /// <summary>Plays the camera shots one after another, forever.</summary>
    [DefaultExecutionOrder(-100)]
    public class CityFilm : MonoBehaviour
    {
        [Serializable]
        public class Shot
        {
            public string name; public float seconds = 6;
            public Vector3 from, to, lookFrom, lookTo; public Vector2 fov = new Vector2(50, 50);
            public Vector2 overgrowth = Vector2.one, dusk, speed = Vector2.one;
            public bool linear;
        }

        public CityMood city; public Camera cam; public Shot[] shots; public CanvasGroup fade;
        public bool playOnStart = true;

        void Pose(Shot s, float u)
        {
            float k = s.linear ? u : Mathf.SmoothStep(0, 1, u);
            var p = Vector3.Lerp(s.from, s.to, k); var l = Vector3.Lerp(s.lookFrom, s.lookTo, k);
            cam.transform.SetPositionAndRotation(p, Quaternion.LookRotation(l - p)); cam.fieldOfView = Mathf.Lerp(s.fov.x, s.fov.y, k);
            city.overgrowth = Mathf.Lerp(s.overgrowth.x, s.overgrowth.y, Mathf.Clamp01(u * 1.25f - 0.1f)); city.dusk = Mathf.Lerp(s.dusk.x, s.dusk.y, u);
            city.timeScale = Mathf.Lerp(s.speed.x, s.speed.y, Mathf.SmoothStep(0, 1, Mathf.Clamp01(u * 2.4f - 1.3f)));
        }

        IEnumerator Start()
        {
            if (!playOnStart) yield break;
            for (int i = 0; ; i = (i + 1) % shots.Length)
            {
                var s = shots[i];
                for (float t = 0; t < s.seconds; t += Time.deltaTime)
                {
                    Pose(s, t / s.seconds);
                    if (fade) fade.alpha = Mathf.Max(1 - t / 0.45f, 1 - (s.seconds - t) / 0.45f, 0);
                    yield return null;
                }
            }
        }
    }
}
